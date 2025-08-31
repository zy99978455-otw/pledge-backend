// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

// 引入多签客户端合约，提供validCall修饰起等权限校验功能
import "../multiSignature/multiSignature.sol";

// 引入 OpenZeppelin 的可枚举集合库，用于操作地址集合
// 弥补mapping和数组的不足
import "@openzeppelin/contracts/utils/structs/EnumerableSet.sol";

/**
    @title AddressPrivileges
    @dev 管理一组有权限执行某些操作的地址 （如 minter），支持多签权限控制
*/
contract AddressPrivileges is MultiSignatureClient {

    // 使用EnumerableSet 扩展 AddressSet类型的功能
    using EnumerableSet for EnumerableSet.AddressSet;

    // 定义一个私有的地址集合，用于存储有权限的铸造者（minters）
    EnumerableSet.AddressSet private _minters;

    // 构造函数，接收一个multiSignature 合约地址作为参数，并传给父合约
    constructor(address multiSignature) multiSignatureClient(multiSignature) public {
    }

    /**
     * @dev 添加一个铸造者
     * @param _addMinter 要添加的铸造者地址
     * @return 添加成功返回true，否则返回false
     */
    function addMinter(address _addMinter) public validCall returns(bool) {
        require(_addMinter != address(0), "Token: zero address");
        return _minters.add(_addMinter);
    }

    /**
     * @dev 删除一个铸造者
     * @param _delMinter 要删除的铸造者地址
     * @return 删除成功返回true，否则返回false
     */
    function delMinter(address _delMinter) public validCall returns(bool) {
        require(_delMinter != address(0), "Token: zero address");
        return _minters.remove(_delMinter);
    }

    /**
     * @dev 获取铸造者数量
     * @return 铸造者数量
     */
    function getMinterLength() public view returns(uint256) {
        return _minters.length();
    }

    /**
     * @dev 检查一个地址是否是铸造者
     * @param account 要检查的地址
     * @return 如果是铸造者返回true，否则返回false
     */
    function isMinter(address account) public view returns(bool) {
        return _minters.contains(account);
    }
    /**
     * @dev 获取指定索引的铸造者地址
     * @param _index 要获取的索引
     * @return 返回指定索引的铸造者地址
     */
    function getMinter(uint256 _index) public view returns(address) {
        require(_index < _minters.length(), "Token: index out of bounds");
        return _minters.at(_index);
    }
    /**
     * @dev 只有minter 才能调用
     */
    modifier onlyMinter() {
        require(isMinter(msg.sender), "Token: caller is not the minter");
        _;
    }
}