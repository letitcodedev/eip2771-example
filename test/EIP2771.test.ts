import { expect } from "chai";
import { ethers } from "hardhat";
import { Forwarder, GaslessToken, GaslessNFT } from "../typechain-types";
import { SignerWithAddress } from "@nomicfoundation/hardhat-ethers/signers";

describe("EIP-2771 Meta Transactions", function () {
  let forwarder: Forwarder;
  let token: GaslessToken;
  let nft: GaslessNFT;
  let deployer: SignerWithAddress;
  let user: SignerWithAddress;      // User who wants gasless tx
  let relayer: SignerWithAddress;   // Relayer who pays gas
  let recipient: SignerWithAddress;

  // Helper to create and sign a forward request
  async function signMetaTx(
    signer: SignerWithAddress,
    to: string,
    data: string
  ) {
    const nonce = await forwarder.getNonce(signer.address);
    const request = {
      from: signer.address,
      to: to,
      value: 0n,
      nonce: nonce,
      data: data,
    };

    const domain = {
      name: "Forwarder",
      version: "1",
      chainId: (await ethers.provider.getNetwork()).chainId,
      verifyingContract: await forwarder.getAddress(),
    };

    const types = {
      ForwardRequest: [
        { name: "from", type: "address" },
        { name: "to", type: "address" },
        { name: "value", type: "uint256" },
        { name: "nonce", type: "uint256" },
        { name: "data", type: "bytes" },
      ],
    };

    const signature = await signer.signTypedData(domain, types, request);
    return { request, signature };
  }

  beforeEach(async function () {
    [deployer, user, relayer, recipient] = await ethers.getSigners();

    // Deploy forwarder
    const Forwarder = await ethers.getContractFactory("Forwarder");
    forwarder = await Forwarder.deploy();

    // Deploy token & NFT with forwarder address
    const Token = await ethers.getContractFactory("GaslessToken");
    token = await Token.deploy(await forwarder.getAddress());

    const NFT = await ethers.getContractFactory("GaslessNFT");
    nft = await NFT.deploy(await forwarder.getAddress());

    // Give user some tokens for testing
    await token.transfer(user.address, ethers.parseEther("1000"));
  });

  describe("ERC20 Gasless Transfer", function () {
    it("User can transfer tokens without paying gas", async function () {
      // User signs a meta-transaction to transfer tokens
      const amount = ethers.parseEther("100");
      const data = token.interface.encodeFunctionData("transfer", [
        recipient.address,
        amount,
      ]);

      const { request, signature } = await signMetaTx(
        user,
        await token.getAddress(),
        data
      );

      // Check balances before
      const userBalanceBefore = await token.balanceOf(user.address);
      const recipientBalanceBefore = await token.balanceOf(recipient.address);

      // Relayer executes the meta-transaction (relayer pays gas!)
      await forwarder.connect(relayer).execute(request, signature);

      // Check balances after
      expect(await token.balanceOf(user.address)).to.equal(
        userBalanceBefore - amount
      );
      expect(await token.balanceOf(recipient.address)).to.equal(
        recipientBalanceBefore + amount
      );

      console.log("  User transferred tokens without paying gas!");
    });

    it("Rejects invalid signatures", async function () {
      const data = token.interface.encodeFunctionData("transfer", [
        recipient.address,
        ethers.parseEther("100"),
      ]);

      // User signs the request
      const { request, signature } = await signMetaTx(
        user,
        await token.getAddress(),
        data
      );

      // Tamper with the request
      request.from = relayer.address; // Wrong sender!

      await expect(
        forwarder.connect(relayer).execute(request, signature)
      ).to.be.revertedWith("Forwarder: invalid signature");
    });
  });

  describe("ERC721 Gasless Mint & Transfer", function () {
    it("User can mint NFT without paying gas", async function () {
      // User signs a meta-transaction to mint
      const data = nft.interface.encodeFunctionData("mint");

      const { request, signature } = await signMetaTx(
        user,
        await nft.getAddress(),
        data
      );

      // Relayer executes (pays gas)
      await forwarder.connect(relayer).execute(request, signature);

      // User owns the NFT!
      expect(await nft.ownerOf(0)).to.equal(user.address);
      console.log("  User minted NFT without paying gas!");
    });

    it("User can transfer NFT without paying gas", async function () {
      // First mint directly for setup
      await nft.connect(user).mint();

      // User signs a meta-transaction to transfer
      const data = nft.interface.encodeFunctionData("transferFrom", [
        user.address,
        recipient.address,
        0,
      ]);

      const { request, signature } = await signMetaTx(
        user,
        await nft.getAddress(),
        data
      );

      // Relayer executes
      await forwarder.connect(relayer).execute(request, signature);

      // Recipient now owns the NFT
      expect(await nft.ownerOf(0)).to.equal(recipient.address);
      console.log("  User transferred NFT without paying gas!");
    });
  });

  describe("Replay Protection", function () {
    it("Cannot replay the same transaction", async function () {
      const data = token.interface.encodeFunctionData("transfer", [
        recipient.address,
        ethers.parseEther("100"),
      ]);

      const { request, signature } = await signMetaTx(
        user,
        await token.getAddress(),
        data
      );

      // First execution succeeds
      await forwarder.connect(relayer).execute(request, signature);

      // Replay attempt fails (nonce already used)
      await expect(
        forwarder.connect(relayer).execute(request, signature)
      ).to.be.revertedWith("Forwarder: invalid signature");

      console.log("  Replay attack prevented!");
    });
  });
});
