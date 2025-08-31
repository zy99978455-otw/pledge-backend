// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "./AddressPrivileges.sol";


// 借贷系统`凭证代币`的逻辑合约
contract DebtToken is ERC20, AddressPrivileges {
    constructor(
        string memory _name,
        string memory _symbol,
        address multiSignature
    ) 
        ERC20(_name, _symbol) 
        AddressPrivileges(multiSignature) 
    { 
        // 构造函数体留空即可
    }
    
    function mint(address _to, uint256 _amount) public onlyMinter returns (bool) {
        _mint(_to, _amount);
        return true;
    }

    function burn(address _from, uint256 _amount) public onlyMinter returns (bool) {
        _burn(_from, _amount);
        return true;
    }
}