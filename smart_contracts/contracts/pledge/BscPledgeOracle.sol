// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "../multiSignature/multiSignatureClient.sol";
import "../AggregatorV3Interface.sol";

/**
 * @title BscPledgeOracle
 * @dev 管理链上资产价格预言机，支持 Chainlink Aggregator 和手动喂价两种方式
 * 所有修改类函数都受多签控制（validCall）
 */
contract BscPledgeOracle is multiSignatureClient {
    // 资产地址（uint表示） => Chainlink Aggregator 接口地址
    mapping(uint256 => AggregatorV3Interface) internal assetMap;

    // 每种资产的精度（小数位数， 如18）
    mapping(uint256 => uint256) internal decimalsMap;

    // 用于手动喂价的资产价格
    mapping(uint256 => uint256) internal priceMap;

    // 全局精度系数（例如 1e8 或 1e6）
    uint256 internal decimals = 1;

    
    constructor(address _multiSignature) multiSignatureClient(_multiSignature) {}

    /**
     * @notice 设置全局精度系数
     * @param newDecimals 新的精度系数
     * @dev 比如Chainlink 返回价格是 1e8， 这里设置为 1e8; 仅多签可见
     */
    function setDecimals(uint256 newDecimals) public validCall {
        decimals = newDecimals;
    }

    /**
     * @notice 设置资产价格
     * @param assets 资产地址数组
     * @param prices 价格数组
     * @dev 仅多签可见
     */
    function setPrices(uint256[] memory assets, uint256[] memory prices) external validCall {
        require(asset.length == price.length, "Input arrays must have equal length");
        for (uint256 i = 0; i < assets.length; i++) {
            priceMap[assets[i]] = prices[i];
        }
    }

    /**
     * @notice 获取多个资产价格
     * @param assets 资产地址数组
     * @return prices 价格数组
     */
    function getPrices(uint256[] memory assets) public view returns (uint256[] memory prices) {
        prices = new uint256[](assets.length);
        for (uint256 i = 0; i < assets.length; i++) {
            prices[i] = getUnderlyingPrice(assets[i]);
        }
    }

    /**
     * @notice 获取单个资产价格
     * @param asset 资产地址
     * @return price 价格
     */
    function getPrice(address asset) public view returns (uint256 price) {
        return getUnderlyingPrice(uint256(uint160(asset)));
    }


    /**
        getUnderlyingPrice(underlying)
                ↓
        是否设置 aggregator？
                ↓
            是 ───→ latestRoundData() 获取 price
                ↓
        按照 tokenDecimals 换算为 18 位精度
                ↓
        返回统一标准价格（uint256）

            否 ───→ 直接返回手动设置的 priceMap[underlying]
     */

    /**
     * @notice 获取底层资产价格
     * @param underlying 底层资产地址（uint表示）
     * @return 价格
     */
    function getUnderlyingPrice(uint256 underlying) public view returns (uint256) {
        AggregatorV3Interface aggregator = assetsMap[underlying];
        if (address(aggregator) != address(0)) {
            //解构赋值，表示我只关心price，其他参数不关心
            // int256是chainlink的接口规范
            (, int256 price,,,) = aggregator.latestRoundData(); 

            require(price > 0, "Invalid aggregator price");

            uint256 tokenDecimals = decimalsMap[underlying];
            
            // 换算为固定精度
            if (tokenDecimals < 18) {
                return uint256(price) / decimals * (10 ** (18 - tokenDecimals));
            } else if (tokenDecimals > 18) {
                return uint256(price) * decimals / (10 ** (tokenDecimals - 18));
            } else {
                return uint256(price) * decimals;
            }
        } else {
            // 如果资产没有Chainlink预言机，则使用手动喂价
            return priceMap[underlying];
        }

    }

    /**
     * @notice 设置单个资产价格
     */
    function setPrice(address asset, uint256 price) public validCall {
        priceMap[uint256(uint160(asset))] = price;
    }

    function setUnderlyingPrice(uint256 underlying, uint256 price) public validCall {
        require(underlying > 0, "Underlying cannot be zero");
        priceMap[underlying] = price;
    }

    /**
     * @notice 设置资产的Chainlink预言机
     * @param asset 资产地址
     * @param aggregator Chainlink预言机地址
     * @param _decimals 资产精度(非价格精度)
     * @dev 仅多签可见
     */
    function setAggregator(address asset, address aggregator, uint256 _decimals) public validCall {
        assetMap[uint256(uint160(asset))] = AggregatorV3Interface(aggregator);
        decimalsMap[uint256(uint160(asset))] = _decimals;
    }

    function setUnderlyingAggregator(uint256 underlying, address aggregator, uint256 _decimals) public validCall {
        require(underlying > 0, "Underlying cannot be zero");
        assetsMap[underlying] = AggregatorV3Interface(aggregator);
        decimalsMap[underlying] = _decimals;
    }

        /**
     * @notice 获取指定资产的 Aggregator 接口地址及小数精度
     */
    function getAssetsAggregator(address asset) public view returns (address, uint256) {
        uint256 key = uint256(uint160(asset));
        return (address(assetsMap[key]), decimalsMap[key]);
    }

    /**
     * @notice 获取指定底层资产的 Aggregator 接口地址及小数精度
     */
    function getUnderlyingAggregator(uint256 underlying) public view returns (address, uint256) {
        return (address(assetsMap[underlying]), decimalsMap[underlying]);
    }
}