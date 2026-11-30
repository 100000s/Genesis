// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

contract WorldGovernmentBinding {
    address public owner;
    mapping(address => bool) public authorizedEnrollers; // ATM / printer operators
    mapping(uint256 => address) public worldToWallet;
    mapping(bytes32 => address) public documentToWallet;
    mapping(bytes32 => address) public biometricToWallet;
    mapping(address => bool) public boundWallet;
    mapping(address => uint256) public walletWorldNullifier;
    mapping(address => bytes32) public walletDocumentHash;
    mapping(address => bytes32) public walletBiometricCommitment;

    event GovernmentBound(address indexed wallet, uint256 indexed worldNullifier, bytes32 indexed documentHash, bytes32 biometricCommitment);
    event EnrollerUpdated(address indexed enroller, bool enabled);

    modifier onlyOwner() { require(msg.sender == owner, "GovBinding: owner only"); _; }
    modifier onlyEnroller() { require(authorizedEnrollers[msg.sender] || msg.sender == owner, "GovBinding: enroller only"); _; }

    constructor() { owner = msg.sender; }

    function setEnroller(address enroller, bool enabled) external onlyOwner {
        authorizedEnrollers[enroller] = enabled;
        emit EnrollerUpdated(enroller, enabled);
    }

    // documentHash = keccak256(passportNumber + issuingAuthority + documentType)
    // biometricCommitment = fuzzyExtractor(biometric) commitment, never raw biometric
    // Called AFTER off-chain passport/DL verification by ATM/printer
    function bindGovernment(
        uint256 worldNullifierHash,
        bytes32 documentHash,
        bytes32 biometricCommitment,
        address wallet
    ) external onlyEnroller returns (bool) {
        require(wallet != address(0), "GovBinding: zero wallet");
        require(documentHash != bytes32(0) && biometricCommitment != bytes32(0), "GovBinding: bad hash");
        require(worldToWallet[worldNullifierHash] == address(0) || worldToWallet[worldNullifierHash] == wallet, "GovBinding: World already bound");
        require(documentToWallet[documentHash] == address(0) || documentToWallet[documentHash] == wallet, "GovBinding: Doc already used");
        require(biometricToWallet[biometricCommitment] == address(0) || biometricToWallet[biometricCommitment] == wallet, "GovBinding: Bio already used");

        worldToWallet[worldNullifierHash] = wallet;
        documentToWallet[documentHash] = wallet;
        biometricToWallet[biometricCommitment] = wallet;
        boundWallet[wallet] = true;
        walletWorldNullifier[wallet] = worldNullifierHash;
        walletDocumentHash[wallet] = documentHash;
        walletBiometricCommitment[wallet] = biometricCommitment;

        emit GovernmentBound(wallet, worldNullifierHash, documentHash, biometricCommitment);
        return true;
    }

    function isBound(address wallet) external view returns (bool) { return boundWallet[wallet]; }
}
