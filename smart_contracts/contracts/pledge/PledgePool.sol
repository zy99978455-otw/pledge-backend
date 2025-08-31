pragma solidity ^0.8.28;

import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "../library/SafeTransfer.sol";
import "../interface/IDebtToken.sol";
import "../interface/IBscPledgeOracle.sol";
import "../interface/IUniswapV2Router02.sol";
import "../multiSignature/multiSignatureClient.sol";

contract PledgePool is ReentrancyGuard, SafeTransfer, multiSignatureClient {
    using SafeMath for uint256;
    using SafeERC20 for IERC20;

    // default decimals
    uint256 constant internal calDecimal = 1e18;    //金额精度
    uint256 constant internal baseDecimal = 1e18;   //费率精度
    uint256 public minAmount = 100e18;             //用户限制

    uint256 public baseYear = 365 days;            //年化收益计算

    enum PoolState{ MATCH, EXECUTION, FINISH, LIQUIDATION, UNDONE}
    PoolState constant defaultChoice = PoolState.MATCH; //默认状态

    //全局暂停开关（紧急停止）
    bool public globalPaused = false;
    // pancake swap router
    address public swapRouter;
    // receiving fee address（平台手续费收款地址）
    address payable public feeAddress;
    // oracle address
    IBscPledgeOracle public oracle;
    // fee
    uint256 public lendFee;
    uint256 public borrowFee;

    // 每个池的基本信息
    struct PoolBaseInfo{
        //uint256 startTime; 不加开始时间，因为即开即用
        uint256 settleTime; //结算时间
        uint256 endTime;    //借贷结束时间
        uint256 interestRate;
        uint256 maxSupply;
        uint256 lendSupply;
        uint256 borrowSupply;
        uint256 martgageRate; //池子的抵押率
        address lendToken;
        address borrowToken;
        PoolState state;
        IDebtToken spCoin;  //
        IDebtToken jpCoin;
        uint256 autoLiquidateThreshold; //自动清算阈值
    }
    // total base pool
    PoolBaseInfo[] public poolBaseInfo; //管理多个动态数组

    // 每个池的数据信息
    struct PoolDataInfo{
        uint256 settleAmountLend;
        uint256 settleAmountBorrow;
        uint256 finishAmountLend;
        uint256 finishAmountBorrow;
        uint256 liquidationAmountLend;
        uint256 liquidationAmountBorrow;
    }
    // total data pool
    PoolDataInfo[] public poolDataInfo;

    // 借款用户信息
    struct BorrowInfo{
        uint256 stakeAmount;           // 当前借款用户的质押金额
        uint256 refundAmount;          // 多余的退款金额
        bool hasNoRefund;              // 默认为false，false = 未退款，true = 已退款
        bool hasNoClaim;               // 默认为false，false = 未认领，true = 已认领
    }
    mapping(address => mapping(uint256 => BorrowInfo)) public userBorrowInfo;

    // 放款用户信息
    struct LendInfo {
        uint256 stakeAmount;          // 当前出借用户的质押金额
        uint256 refundAmount;         // 超额退款金额
        bool hasNoRefund;             // 默认为false，false = 无退款，true = 已退款
        bool hasNoClaim;              // 默认为false，false = 无索赔，true = 已索赔
    }

    // Info of each user that stakes tokens.  {user.address : {pool.index : user.lendInfo}}
    mapping (address => mapping (uint256 => LendInfo)) public userLendInfo;

    // 借出事件
    // 借出存款事件，from是借出者地址, token是借出的代币地址， amount是借出的数量， mintAmount是生成的数量
    event DepositLend(address indexed from, address indexed token, uint256 amount, uint256 mintAmount);
    // 借出退款事件，from是退款者地址，token是退款的代币地址，refund是退款的数量
    event RefundLend(address indexed from, address indexed token, uint256 amount, uint256 refundAmount);
    // 借出索赔事件，from是索赔者地址，token是索赔的代币地址，amount是索赔的数量
    event ClaimLend(address indexed from, address indexed token, uint256 amount);
    // 借出提取事件，from是提取者地址，token是提取的代币地址，amount是提取的数量, withdrawAmount是提取的数量
    event WithdrawLend(address indexed from, address indexed token, uint256 amount, uint256 withdrawAmount);

    // 借入事件
    // 借入存款事件，from是借入者地址, token是借入的代币地址， amount是借入的数量， mintAmount是生成的数量
    event DepositBorrow(address indexed from, address indexed token, uint256 amount, uint256 mintAmount);
    // 借入退款事件，from是退款者地址，token是退款的代币地址，refund是退款的数量
    event RefundBorrow(address indexed from, address indexed token, uint256 amount, uint256 refund);
    // 接入提取事件，from是提取者地址，token是提取的代币地址，amount是提取的数量，burnAmount是销毁的数量
    event WithdrawBorrow(address indexed from, address indexed token, uint256 amount, uint256 burnAmount);
    // 借入索赔事件，from是索赔者地址，token是索赔的代币地址，amount是索赔的数量
    event ClaimBorrow(address indexed from, address indexed token, uint256 amount);

    // 交换事件，fromCoin是交换前的币种地址，toCoin是交换后的币种地址， fromValue是交换前的数量，toValue是交换后的数量
    event Swap(address indexed fromCoin, address indexed toCoin, uint256 fromValue, uint256 toValue);
    // 设置交换路由器地址事件，oldSwapRouter是旧的交换路由器地址，newSwapRouter是新的交换路由器地址
    event SetSwapRouter(address indexed oldSwapRouter, address indexed newSwapRouter);

    // 紧急事件
    // 紧急接入提取事件， from是提取者地址， token是提取的代币地址， amount是提取的数量
    event EmergencyBorrowWithdraw(address indexed from, address indexed token, uint256 amount);
    // 紧急借出提取事件， from是提取者地址， token是提取的代币地址， amount是提取的数量
    event EmergencyLendWithdraw(address indexed from, address indexed token, uint256 amount);

    // 状态改变事件，pid是项目id，beforeState是改变前的状态，afterState是改变后的状态
    event StateChange(uint256 indexed pid, PoolState beforeState, PoolState afterState);

    // 设置费用事件，newLendFee是新的借出费用，newBorrowFee是新的借入费用
    event SetFee(uint256 indexed newLendFee, uint256 indexed newBorrowFee);
    // 设置费用地址事件，oldFeeAddress是旧的费用地址，newFeeAddress是新的费用地址
    event SetFeeAddress(address indexed oldFeeAddress, address indexed newFeeAddress);

    // 设置最小数量事件，oldMinAmount是旧的最小数量，newMinAmount是新的最小数量
    event SetMinAmount(uint256 indexed oldMinAmount, uint256 indexed newMinAmount);

    constructor(
        address _oracle,
        address _swapRouter,
        address payable _feeAddress,
        address _multiSignature
    ) multiSignatureClient(_multiSignature) public {
        require(_oracle != address(0), "Is zero address");
        require(_swapRouter != address(0), "Is zero address");
        require(_feeAddress != address(0), "Is zero address");

        oracle = IBscPledgeOracle(_oracle);
        swapRouter = _swapRouter;
        feeAddress = _feeAddress;
        lendFee = 0;
        borrowFee = 0;
    }


    function setFee(uint256 _lendFee, uint256 _borrowFee) validCall external { //validCall 多签验证
        lendFee = _lendFee; //放贷方手续费
        borrowFee = _borrowFee; //借款方手续费
        emit SetFee(lendFee, borrowFee);
    }

    function setSwapRouter(address _swapRouter) validCall external {
        require(_swapRouter != address(0), "Is zero address");
        emit SetSwapRouter(swapRouter, _swapRouter);
        swapRouter = _swapRouter;
    }

    function setFeeAddress(address payable _feeAddress) validCall external{
        require(_feeAddress != address(0), "Is zero address");
        emit SetFeeAddress(feeAddress, _feeAddress);
        feeAddress = _feeAddress;
    }

    function setMinAmount(uint256 _minAmount) validCall external {
        emit SetMinAmount(minAmount, _minAmount);
        minAmount = _minAmount;
    }
    // 获取池子数量
    function poolLength() external view returns (uint256) {
        return poolBaseInfo.length;
    }

    // 创建一个池子
    function createPoolInfo(
        uint256 _settleTime,
        uint256 _endTime,
        uint256 _interestRate,
        uint256 _maxSupply,
        uint256 _martgageRate,
        address _lendToken,
        address _borrowToken,
        IDebtToken _spCoin,
        IDebtToken _jpCoin,
        uint256 _autoLiquidateThreshold
    ) public validCall{
        require(_settleTime < _endTime, "createPool: end time greater than settle time");
        require(_jpToken != address(0), "createPool: jpToken is zero address");
        require(_spToken != address(0), "createPool: spToken is zero address");

        // 推入基础池信息
        poolBaseInfo.push(PoolBaseInfo({
            settleTime: _settleTime,
            endTime: _endTime,
            interestRate: _interestRate,
            maxSupply: _maxSupply,
            lendSupply: 0,
            borrowSupply: 0,
            martgageRate: _martgageRate,
            lendToken: _lendToken,
            borrowToken: _borrowToken,
            state: defaultChoice,
            spCoin: _spCoin,
            jpCoin: _jpCoin,
            autoLiquidateThreshold: _autoLiquidateThreshold
        }));

        // 推入数据池信息
        poolDataInfo.push(PoolDataInfo({
            settleAmountLend: 0,
            settleAmountBorrow: 0,
            finishAmountLend: 0,
            finishAmountBorrow: 0,
            liquidationAmountLend: 0,
            liquidationAmountBorrow: 0
        }));

    function getPoolState(uint256 _pid) public view returns (uint256) {
        PoolBaseInfo storage pool = poolBaseInfo[_pid];
        return uint256(pool.state);
    }


    function depositLend(uint256 _pid, uint256 _stakeAmount) external payable nonReentrant notPause timeBefore(_pid) stateMatch(_pid) {
        // 时间和状态的限制
        PoolBaseInfo storage pool = poolBaseInfo[_pid];
        LendInfo storage lendInfo = userLendInfo[msg.sender][_pid];
        // 边界条件
        require(_stakeAmount <= (pool.maxSupply).sub(pool.lendSupply), "depositLend: 数量超过限制");
        uint256 amount = getPayableAmount(pool.lendToken, _stakeAmount);
        require(amount > minAmount, "depositLend: 数量小于最小限制");
        // 保存借款用户信息
        lendInfo.hasNoClaim = false;
        lendInfo.hasNoRefund = false;
        if (pool.lendToken == address(0)) {
            lendInfo.stakeAmount = lendInfo.stakeAmount.add(msg.value);
            pool.lendSupply = 
        } else {
            lendInfo.stakeAmount = lendInfo.stakeAmount.add(_stakeAmount);
            pool.lendSupply = pool.lendSupply.add(_stakeAmount);
        }
        emit DepositLend(msg.sender, pool.lendToken, _stakeAmount, _amount);
    }

    /**
     * @notice 退还过量存款给存存款人
     * @param _pid 池子id
     * @dev  池状态不等于匹配和未完成
     */
    function refundLend(uint256 _pid) external nonReentrant timeAfter(_pid) stateNotMatchUndone(_pid) {
        PoolBaseInfo storage pool = poolBaseInfo[_pid];
        PoolDataInfo storage data = poolDataInfo[_pid];
        LendInfo storage lendInfo = userLendInfo[msg.sender][_pid];
        // 限制金额
        require(lendInfo.stakeAmount > 0, "refundLend: 没有质押"); // 需要用户已经质押了一定数量
        require(pool.lendSupply.sub(data.settleAmountLend) > 0, "refundLend: 没有可退款数量"); // 需要池子有可退款数量
        require(!LendInfo.hasNoRefund, "refundLend: repeat refund") // 需要用户没有重复退款

        // 用户份额 = 当前质押金额 / 池子总质押金额
        uint256 userShare = lendInfo.stakeAmount.mul(calDecimal).div(pool.lendSupply);
        // 退款金额 = 池子可退款金额 * 用户份额
        uint256 refundAmount = (pool.lendSupply.sub(data.settleAmountLend)).mul(userShare).div(calDecimal);
        // 退款操作
        _redeem(msg.sender, pool.lendToken, refundAmount);
        // 更新用户信息
        lendInfo.hasNoRefund = true;
        lendInfo.refundAmount = lendInfo.refundAmount.add(refundAmount);
        emit RefundLend(msg.sender, pool.lendToken, refundAmount); // 触发退款事件
    }

    /**
     * @notice 池状态不等于匹配和未完成
     * @param _pid 池子id
     * @dev  存款人接收 sp_token, 主要功能是让存款人领取 sp_token
     */
    function claimLend(uint256 _pid) external nonReentrant notPause timeAfter(_pid) stateNotMatchUndone(_pid) {
        PoolBaseInfo storage pool = poolBaseInfo[_pid]; //获取池的基本信息
        PoolDataInfo storage data = poolDataInfo[_pid]; //获取池的数据信息
        LendInfo storage lendInfo = userLendInfo[msg.sender][_pid]; //获取用户的借款信息

        // 金额限制
        require(lendInfo.stakeAmount > 0, "claimLend: 不能领取 sp_token"); //需要用户的质押金额大于0
        require(!lendInfo.hasNoClaim, "claimLend: 不能再次领取"); //用户不能再次领取

        // 用户份额 = 当前质押金额 / 池子总质押金额
        uint256 userShare = lendInfo.stakeAmount.mul(calDecimal).div(pool.lendSupply);
        // totalSpAmount = settleAmountLend
        uint256 totalSpAmount = data.settleAmountLend; //总的Sp金额等于借款结算金额
        // 用户可领取的Sp金额 = 总的Sp金额 * 用户份额
        uint256 spAmount = totalSpAmount.mul(userShare).div(calDecimal);

        // 铸造sp_token
        pool.spCoin.mint(msg.sender, spAmount);
        // 更新领取标志
        lendInfo.hasNoClaim = true;
        emit ClaimLend(msg.sender, pool.borrowToken, spAmount); // 触发领取借款事件
    }

    /** 
     * @notice 提取借款
     * @param _pid 池子id
     * @param _spAmount 提取的sp_token数量
     * @dev  池状态为完成或清算
     */
    function withdrawLend(uint256 _pid, uint256 _spAmount) external nonReentrant notPause stateFinishLiquidation(_pid) {
        PoolBaseInfo storage pool = poolBaseInfo[_pid];
        PoolDataInfo storage data = poolDataInfo[_pid];
        require(_spAmount > 0, "withdrawLend: 取款金额为0");

        // 销毁 sp_token
        pool.spCoin.burn(msg.sender, _spAmount);
        // 计算销毁份额
        uint256 totalSpAmount = data.settleAmountLend;
        // sp份额 = _spAmount / totalSpAmount
        uint256 spShare = _spAmount.mul(calDecimal).div(totalSpAmount);

        // 完成
        if (pool.state == PoolState.FINISH) {
            require(block.timestamp > pool.endTime, "withdrawLend: 未到结束时间");
            // 赎回金额 = finishAmountLend * spShare
            uint256 redeemAmount = data.finishAmountLend.mul(spShare).div(calDecimal);
            // 退款动作
            _redeem(msg.sender, pool.lendToken, redeemAmount);
            emit WithdrawLend(msg.sender, pool.lendToken, redeemAmount);
        }

        // 清算
        if (pool.state == PoolState.LIQUIDATION) {
            require(block.timestamp > pool.endTime, "withdrawLend: 未到结束时间")
            // 赎回金额 = liquidationAmountLend * spShare
            uint256 redeemAmount = data.liquidationAmountLend.mul(spShare).div(calDecimal);
            // 退款动作
            _redeem(msg.sender, pool.lendToken, redeemAmount);
            emit WithdrawLend(msg.sender, pool.lendToken, redeemAmount, _spAmount);
        }
    }

    /**
     * @notice 紧急提取贷款
     * @param _pid 池子id
     * @dev  池状态为未完成
     */
    function emergencyLendWithdrawal(uint256 _pid) external nonReentrant notPause stateUndone(_pid) {
        PoolBaseInfo storage pool = poolBaseInfo[_pid]; //获取池的基本信息
        require(pool.lendSupply > 0, "emergencyLend: not withdrawal"); // 要求贷款供应大于0
        // 贷款紧急提款
        LendInfo storage lendInfo = userLendInfo[msg.sender][_pid]; //获取用户的贷款信息
        // 限制金额
        require(lendInfo.stakeAmount > 0, "refundLend: not pledged"); // 要求用户已经质押了一定数量
        require(!lendInfo.hasNoRefund, "refundLend: again refund"); // 要求用户没有重复退款

        // 退款操作
        _redeem(msg.sender, pool.lendToken, lendInfo.stakeAmount); // 执行赎回操作
        // 更新用户信息
        lendInfo.hasNoRefund = true; //设置没有退款为真
        emit EmergencyLendWithdraw(msg.sender, pool.lendToken, lendInfo.stakeAmount); // 触发紧急提款事件
    }

    /**
     * @notice 检查是否结算
     * @param _pid 池子id
     * @dev  检查是否结算
     */
    function checkoutSettle(uint256 _pid) external public view returns(bool) {
        return block.timestamp > poolBaseInfo[_pid].settleTime;
    }

    /**
     * @notice 结算
     * @param _pid 池子id
     * @dev  结算
     */
    function settle(uint256 _pid) public validCall {
        // 获取基础池信息
        PoolBaseInfo storage pool = poolBaseInfo[_pid];
        // 获取数据池信息
        PoolDataInfo storage data = poolDataInfo[_pid];
        // 需要当前时间大于池子的结算时间
        require(block.timestamp > poolBaseInfo[_pid].settleTime, "settle: 小于结算时间");
        // 池子的状态必须是匹配状态
        require(pool.state == PoolState.MATCH, "settle: 池子状态必须是匹配");
        if (pool.lendSupply > 0 && pool.borrowSupply > 0) {
            // 获取标的物价格
            uint256[2] memory price = getUnderlyingPriceView(_pid);

            // 总保证金价值 = 保证金数量 * 保证金价格
            uint256 totalValue = pool.borrowSupply.mul(prices[1].mul(calDecimal)).div(prices[0]).div(calDecimal);
            // 转换为稳定币价值
            uint256 actualValue = totalValue.mul(baseDecimal).div(pool.martgageRate);

            if (pool.lendSupply > actualValue) {
                // 总借款大于总借出
                data.settleAmountLend = actualValue;
                data.settleAmountBorrow = pool.lendSupply;
            } else {
                // 总借款小于总借出
                data.settleAmountLend = pool.lendSupply;
                data.settleAmountBorrow = pool.lendSupply.mul(pool.martgageRate).div(prices[1].mul(baseDecimal)).div(prices[0]);
            }
            // 更新池子状态
            pool.state = PoolState.EXECUTION;
            emit StateChange(_pid, uint256(PoolState.MATCH), uint256(PoolState.EXECUTION));
        } else {
            // 极端情况，借款或借出任一方为0
            pool.state = PoolState.UNDONE;
            data.settleAmountLend = pool.lendSupply;
            data.settleAmountBorrow = pool.borrowSupply;
            // 触发事件
            emit StateChange(_pid, uint256(PoolState.MATCH), uint256(PoolState.UNDONE));
        }
    }

    /**
     * @notice 完成
     * @param _pid 池子id
     * @dev  完成一个借贷池的操作，包括计算利息，执行交换操作，赎回费用和更新池子状态等步骤
     */
    function finish(uint256 _pid) public validCall {
        // 获取基础池子信息和数据信息
        PoolBaseInfo storage pool = poolBaseInfo[_pid];
        PoolDataInfo storage data = poolDataInfo[_pid];

        // 验证当前区块的时间戳是否大于池子的结束时间
        require(block.timestamp > poolBaseInfo[_pid].endTime, "finish: 未到结束时间");
        // 验证池子的状态是否为执行状态(正常运作状态)
        require(pool.state == PoolState.EXECUTION, "finish: 池子状态必须是执行");

        // 获取借款和贷款的token
        (address token0, address token1) = (pool.borrowToken, pool.lendToken);

        // 计算时间比率 = ((结束时间 - 开始时间) * 精度单位）/ 365天
        // 时间比率 是 某段时间占一年时间的比例
        uint256 timeRate = ((pool.endTime - pool.settleTime).mul(baseDecimal)).div(baseYear);

        // 计算利息 = 时间比率 * 利率 * 结算贷款金额
        // 结算的状态是 FINISH（周期时间结束）
        uint256 interest = timeRatio.mul(pool.interestRate.mul(data.settleAmountLend)).div(1e16);

        // 计算贷款金额 = 结算贷款金额 + 利息
        uint256 lendAmount = data.settleAmountLend.add(interest);

        // 计算销售金额 = 贷款本金金额 * (1 + 贷款费)
        // 销售金额 是 贷款金额加上贷款费用后的总金额，也就是借款人最终需要偿还的金额
        uint256 sellAmount = lendAmount.mul(lendFee.add(baseDecimal)).div(baseDecimal);

        // 两种代币之间的交换
        (uint256 amountSell, uint256 amountIn) = _sellExactAmount(swapRouter, token0, token1, sellAmount);

        // 验证交换后的金额是否大于等于贷款金额
        // 滑点 是 交换后的金额与贷款金额之间的差额
        require(amountIn >= lendAmount, "finish: Slippage is too high");

        // 如果交换后的金额大于贷款金额， 计算费用并赎回
        if (amountIn > lendAmount) {
            uint256 feeAmount = amountIn.sub(lendAmount);

            // 贷款费
            _redeem(feeAddress, pool.lendToken, feeAmount);
            data.finishAmountLend = amountIn.sub(feeAmount);
        } else {
            data.finishAmountLend = amountIn;
        }
        
        // 计算剩余的借款金额并赎回借款费
        uint256 remianNowAmount = data.settleAmountBorrow.sub(amountSell);
        uint256 remianBorrowAmount = redeemFees(borrowFee, pool.borrowToken, remianNowAmount);
        data.finishAmountBorrow = remianBorrowAmount;

        // 更新池子状态为完成
        pool.state = Poolstate.FINISH;

        // 触发状态改变事件
        emit StateChange(_pid, uint256(PoolState.EXECUTION), uint256(PoolState.FINISH));
    }

    /**
     * @notice 检查是否清算
     * @param _pid 池子id
     * @dev  检查是否清算
     */
    function checkoutLiquidation(uint256 _pid) external view returns(bool) {
        PoolBaseInfo storage pool = poolBaseInfo[_pid];
        PoolDataInfo storage data = poolDataInfo[_pid];
        // 保证金价格
        uint256[2] memory prices = getUnderlyingPriceView(_pid);  //获取标的价格视图
        // 保证金当前价值 = 保证金数量 * 保证金价格
        uint256 borrowValueNow = data.settleAmountBorrow.mul(prices[1].mul(calDecimal).div(prices[0])).div(calDecimal);
        // 清算阈值 = settleAmountLend * (1 + autoLiquidateThreshold)
        uint256 valueThreshold = data.settleAmountLend.mul(baseDecimal.add(pool.autoLiquidateThreshold)).div(baseDecimal);
        return borrowValueNow < valueThreshold;  // 如果保证金当前价值小于清算阈值，则返回true, 否则返回false
    }

    function liquidate(uint256 _pid) public validCall {
        PoolDataInfo storage data = poolDataInfo[_pid];
        PoolBaseInfo storage pool = poolBaseInfo[_pid];
        require(block.timestamp > pool.endTime, "现在的时间小于匹配时间");
        require(pool.state == PoolState.EXECUTION, "现在的时间小于匹配时间");
        require(pool.state == PoolState.EXECUTION, "liquidate: 池子的状态必须是执行状态");

        // sellamount
        (address token0, address token1) = (pool.borrowToken, pool.lendToken);
        // 时间比率 = ((结束时间 - 开始时间) * 精度单位）/ 365天
        uint256 timeRatio = ((pool.endTime - pool.settleTime).mul(baseDecimal)).div(baseYear);
        // 利息 = 时间比率 * 利率 * 结算贷款金额
        uint256 interest = timeRatio.mul(pool.interestRate.mul(data.settleAmountLend)).div(1e16);
        // 贷款金额 = 结算贷款金额 + 利息
        uint256 lendAmount = data.settleAmountLend.add(interest);

        // sellamount = lendAmount * (1 + lendFee)
        // 添加贷款费用
        uint256 sellAmount = lendAmount.mul(lendFee.add(baseDecimal)).div(baseDecimal);
        (uint256 amountSell, uint256 amountIn) = _sellExactAmount(swapRouter, token0, token1, sellAmount); // 卖出准确的金额

        // 可能会有滑点， amountIn - lendAmount < 0
        if (amountIn > lendAmount) {
            uint256 feeAmount = amountIn.sub(lendAmount); // 费用金额
            // 贷款金额
            _redeem(feeAddress, pool.lendToken, feeAmount);
            data.liquidationAmountLend = amountIn.sub(feeAmount);
        } else {
            data.liquidationAmountLend = amountIn;
        }

        // 借款费用 liquidationAmountBorrow
        uint256 remianNowAmount = data.settleAmountBorrow.sub(amountSell); // 剩余的现在金额
        uint256 remianBorrowAmount = redeemFees(borrowFee, pool.borrowToken, remianNowAmount); // 剩余的借款金额
        data.liquidationAmountBorrow = remianBorrowAmount;
        // 更新池子状态 
        pool.state = PoolState.LIQUIDATION;
        // 事件
        emit StateChange(_pid, uint256(PoolState.EXECUTION), uint256(PoolState.LIQUIDATION));
    }
}



