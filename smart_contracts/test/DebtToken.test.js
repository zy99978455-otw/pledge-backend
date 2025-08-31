const { expect } = require("chai");
const { show } = require("./helper/meta.js");

describe("DebtToken", function() {
    let debtToken;
    beforeEach(async () => {
        [minter, alice, bob, carol, _] = await ethers.getSigners();
        const DebtToken = await ethers.getContractFactory("DebtToken");
        debtToken = await DebtToken.deploy("spBUSD_1", "sp_BUSD_1");
    });

    it("check if mint right", async function() {
        let amount = await debtToken.totalSupply();
        show({amount});
        expect(await debtToken.totalSupply()).to.equal((BigInt(0).toString()));
        // mint
        await debtToken.addMinter(minter.address);
        await debtToken.connect(minter).mint(minter.address, BigInt(100000000 * 1e18));
        expect(await debtToken.balanceOf(minter.address)).to.equal((BigInt(100000000 * 1e18).toString()));
    })

    it("can not mint without authorization", async function() {
        await expect(debtToken.connect(alice).mint(bob.address, 100000)).to.be.revertedWith("Token: caller is not the minter");
    })
})
