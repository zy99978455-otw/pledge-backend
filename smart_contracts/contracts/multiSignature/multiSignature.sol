// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "./multiSignatureClient.sol";
import "../library/WhiteListAddress.sol";

contract MultiSignature is MultiSignatureClient {
    // 引入库， 使 address[] 类型可以直接调用 WhiteListAddress 库中的方法
    using WhiteListAddress for address[];

    // 默认的签名申请索引，从第一个申请开始
    uint256 private constant DEFAULT_INDEX = 0;

    // 多签拥有者列表， 只有这些地址才能进行签名和撤回签名
    address[] public signatureOwners;

    // 多签执行所需的最小签名数量（阈值）
    uint256 public threshold;

    // 签名申请结构体，每一个申请包含发起人和签名地址列表
    struct SignatureInfo {
        address applicant;  // 发起签名申请的人
        address[] signatures;   // 所有已签名地址列表
    }

    // 每个消息哈希（msgHash）可能对应多个申请（SignatureInfo数组）
    // 例如某个交易可能反复被申请、签名、撤回
    mapping(bytes32 => SignatureInfo[]) public signatureMap;

    // 事件：更换签名拥有者时触发
    event TransferOwner(
        address indexed sender,     // 谁触发了更换
        address indexed oldOwner,   // 被替换的旧签名人
        address indexed newOwner    // 新签名人
        );

    // 事件：创建签名申请时触发
    event CreateApplication(
        address indexed from,  // 发起签名的人
        address indexed to,     // 目标地址（可能代表操作对象）
        bytes32 indexed msghash // 唯一标识该申请的哈希
        );

    // 事件：某人签署了某个 msgHash 对应的某个申请
    event SignApplication(
        address indexed from,   // 签名人地址
        bytes32 indexed msgHash,    // 对应的签名请求哈希
        uint256 index   // 是signatureMap[msgHash] 中第几个申请
        );

    // 事件：某人撤销了之前的签名
    event RevokeApplication(
        address indexed from,   // 撤销人地址
        bytes32 indexed msgHash,    // 对应的签名请求哈希
        uint256 index   // 是signatureMap[msgHash] 中第几个申请
        );

    contructor(address[] memory owners, uint256 limitedSignNum) MultiSignatureClient(address(this)) {
        require(owner.length >= limitedSignNum, "Multisignature: threshold exceeds owner count");
        signatureOwners = owners;
        threshold = limitedSignNum;
    }

    function transferOwner(uint256 index, address newOwner) public onlyOwner validCall {
        require(index < signatureOwners.length, "MultiSignature: owner index out of bounds");
        emit TransferOwner(msg.sender, signatureOwners[index], newOwner);
        signatureOwners[index] = newOwner;
    }

    function createApplication(address to) external returns (uint256) {
        bytes32 msghash = getApplicationHash(msg.sender, to);
        uint256 index = signatureMap[msghash].length;
        signatureMap[msghash].push(SignatureInfo(msg.sender, new address[](0)));
        emit CreateApplication(msg.sender, to, msghash);
        return index;
    }

    function signApplication(bytes32 msghash) external onlyOwner validIndex(msghash, DEFAULT_INDEX) validCall {
        signatureMap[msghash][DEFAULT_INDEX].signatures.addWhiteListAddress(msg.sender);
        emit SignApplication(msg.sender, msghash, DEFAULT_INDEX);
    }

    function revokeSignApplication(bytes32 msghash) external onlyOwner validIndex(msghash, DEFAULT_INDEX) validCall {
        signatureMap[msghash][DEFAULT_INDEX].signatures.removeWhiteListAddress(msg.sender);
        emit RevokeApplication(msg.sender, msghash, DEFAULT_INDEX);
    }

    function getValidSignature(bytes32 msghash, uint256 lastIndex) external view returns (uint256) {
        SignatureInfo[] storage info = signatureMap[msghash];
        for (uint256 i = lastIndex; i < info.length; i++) {
            if (info[i].signatures.length >= threshold) {
                return i + 1;
            }
        }
        return 0;
    }

    function getApplicationInfo(bytes32 msghash, uint256 index) public view validIndex(msghash, index) returns (address, address[] memory) {
        SignatureInfo storage info = signatureMap[msghash][index];
        return (info.applicant, info.signatures);
    }

    function getApplicationCount(bytes32 msghash) public view returns (uint256) {
        return signatureMap[msghash].length;
    }

    function getApplicationHash(address from, address to) public pure returns (bytes32) {
        return keccak256(abi.encodePacked(from, to));
    }

    modifier onlyOwner {
        require(signatureOwners.isEligibleAddress(msg.sender), "MultiSignature: caller not in owner list");
        _;
    }

    modifier validIndex(bytes32 msghash, uint256 index) {
        require(index < signatureMap[msghash].length, "MultiSignature: index out of bounds");
        _;
    }
}
