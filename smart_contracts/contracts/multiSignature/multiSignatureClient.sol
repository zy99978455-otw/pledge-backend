// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

interface IMultiSignature {
    // 获取有效签名的数量
    function getValidSignature(bytes32 msghash, uint256 lastIndex) external view returns (uint256);
}

contract MultiSignatureClient {
    // 多签合约地址存储位置的 slot 固定哈希
    uint256 private constant MULTI_SIGNATURE_POSITION = uint256(keccak256("org.multiSignature.storage"));
    uint256 private constant DEFAULT_INDEX = 0;

    constructor(address multiSignature) {
        require(multiSignature != address(0), "MultiSignatureClient: zero address");
        saveValue(MULTI_SIGNATURE_POSITION, uint256(uint160(multiSignature)));
    }

    function getMultiSignatureAddress() public view returns (address) {
        return address(uint160(getValue(MULTI_SIGNATURE_POSITION)));
    }

    modifier validCall() {
        checkMultiSignature();
        _;
    }

    function checkMultiSignature() internal view {
        bytes32 msghash = keccak256(abi.encodePacked(msg.sender, address(this)));
        address multiSign = getMultiSignatureAddress();
        uint256 newIndex = IMultiSignature(multiSign).getValidSignature(msghash, DEFAULT_INDEX);
        require(newIndex > DEFAULT_INDEX, "MultiSignatureClient: tx not approved");
    }

    function saveValue(uint256 position, uint256 value) internal {
        assembly {
            sstore(position, value)
        }
    }

    function getValue(uint256 position) internal view returns (uint256 value) {
        assembly {
            value := sload(position)
        }
    }
}
