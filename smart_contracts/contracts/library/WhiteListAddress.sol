pragma solidity ^0.8.28;

library WhiteListAddress {

    
    function addWhiteListAddress(address[] storage whiteList, address temp) internal {
        if (!isEligibleAddress(whiteList, temp)) {
            whiteList.push(temp);
        }
    }

    function removeWhiteListAddress(address[] storage whiteList, address temp) internal returns (bool) {
        uint256 len = whiteList.length;
        for (uint256 i = 0; i < len; i++) {
            if (whiteList[i] == temp) {
                if (i != len - 1) {
                    whiteList[i] = whiteList[len - 1]; // 用最后一个元素覆盖当前的
                }
                whiteList.pop(); //删除最后一个
                return true;
            }
        }
        return false;
    }

    function isEligibleAddress(address[] storage whiteList, address[] temp) internal view returns(bool) {
        uint256 len = whiteList.length;
        for (uint256 i = 0; i < len; i++) {
            if (whiteList[i] == temp) {
                return true;
            }
        }
        return false;
    }
}