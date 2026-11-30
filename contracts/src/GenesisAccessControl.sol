// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

contract GenesisAccessControl {
    address public owner;

    // identityId = keccak256(soulboundMasterKeyCommitment) - never raw key
    // In practice identityId = wallet from WorldGovernmentBinding, or GenesisIdentityRegistry address
    struct AccessMethod {
        bool active;
        uint8 methodType; // 0=Biometric, 1=Passphrase, 2=PhoneSecureEnclave, 3=ATMPIN, 4=HardwareKey
        bytes32 commitment; // hash of device key / passphrase verifier, never secret
        uint64 addedAt;
        uint64 lastUsed;
        string label;
    }

    mapping(address => mapping(bytes32 => AccessMethod)) public methods; // wallet -> methodHash -> method
    mapping(address => bytes32[]) public methodList;
    mapping(address => uint8) public requiredMethodsForHighValue; // default 1, set to 2 for Issuance withdrawals
    mapping(address => bool) public primaryVerified;

    event PrimaryVerified(address indexed wallet);
    event MethodAdded(address indexed wallet, bytes32 indexed methodHash, uint8 methodType, string label);
    event MethodRevoked(address indexed wallet, bytes32 indexed methodHash);
    event HighValueThresholdUpdated(address indexed wallet, uint8 required);

    modifier onlyOwner() { require(msg.sender == owner, "Access: owner only"); _; }
    modifier onlyWalletOrOwner(address wallet) { require(msg.sender == wallet || msg.sender == owner, "Access: wallet/owner only"); _; }

    constructor() { owner = msg.sender; }

    // Call once after WorldGovernmentBinding + GenesisIdentityRegistry verification.
    // The owner/enroller is responsible for authenticating the primary commitment off-chain.
    function verifyPrimary(address wallet, bytes32 primaryCommitment) external onlyOwner {
        require(wallet != address(0), "Access: zero wallet");
        require(primaryCommitment != bytes32(0), "Access: bad primary commitment");
        primaryVerified[wallet] = true;
        emit PrimaryVerified(wallet);
    }

    // The wallet itself (or recovery owner) must authorize additions.
    function addMethod(address wallet, bytes32 methodHash, uint8 methodType, bytes32 commitment, string calldata label)
        external
        onlyWalletOrOwner(wallet)
    {
        require(primaryVerified[wallet], "Access: primary not verified");
        require(methodType <= 4, "Access: invalid method type");
        require(methodHash != bytes32(0) && commitment != bytes32(0), "Access: bad method");
        require(!methods[wallet][methodHash].active, "Access: method exists");
        methods[wallet][methodHash] = AccessMethod(true, methodType, commitment, uint64(block.timestamp), 0, label);
        methodList[wallet].push(methodHash);
        emit MethodAdded(wallet, methodHash, methodType, label);
    }

    // The wallet itself (or recovery owner) must authorize revocation.
    function revokeMethod(address wallet, bytes32 methodHash) external onlyWalletOrOwner(wallet) {
        require(methods[wallet][methodHash].active, "Access: not active");
        methods[wallet][methodHash].active = false;
        emit MethodRevoked(wallet, methodHash);
    }

    function setHighValueThreshold(address wallet, uint8 required) external onlyWalletOrOwner(wallet) {
        require(required >= 1 && required <= 3, "Access: bad threshold");
        requiredMethodsForHighValue[wallet] = required;
        emit HighValueThresholdUpdated(wallet, required);
    }

    function isMethodActive(address wallet, bytes32 methodHash) external view returns (bool) {
        return methods[wallet][methodHash].active;
    }

    function getMethods(address wallet) external view returns (bytes32[] memory) { return methodList[wallet]; }
    function getMethod(address wallet, bytes32 methodHash) external view returns (AccessMethod memory) { return methods[wallet][methodHash]; }
}
