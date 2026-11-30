// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface INoteRegistryVault {
    struct Metadata {
        uint256 denomination;
        bytes32 vaultId;
        bytes32 designVersion;
        bytes32 controllerSignature;
        bytes32 issuerSignature;
        uint64 issuedAt;
        bytes32 origin;
        bytes32 atmSignature;
        uint64 lastScanAt;
        bytes32 lastScanLocation;
        uint16 conditionScore;
        bytes32 noteHash;
    }

    function issue(bytes32 serial, uint256 denomination, bytes32 vaultId, Metadata calldata note) external;
    function recordScan(bytes32 serial, bytes32 atmSignature, uint64 scanAt, bytes32 location, uint16 conditionScore) external;
}

contract BearerNoteVault {
    INoteRegistryVault public noteRegistry;
    address public owner;
    address public atmVerifier;
    mapping(bytes32 => bool) public redeemed;
    mapping(bytes32 => uint256) public serialDenomination;
    mapping(bytes32 => bytes32) public serialVaultId;

    event BearerIssued(bytes32 indexed serial, uint256 denomination, bytes32 vaultId);
    event BearerDeposited(bytes32 indexed serial, address indexed toWallet, uint256 denomination);
    event BearerScanRecorded(bytes32 indexed serial, bytes32 atmSignature);

    modifier onlyOwner() { require(msg.sender == owner, "Vault: owner only"); _; }
    modifier onlyATMVerifier() { require(msg.sender == atmVerifier || msg.sender == owner, "Vault: ATM only"); _; }

    constructor(address _noteRegistry, address _atmVerifier) {
        require(_noteRegistry != address(0), "Vault: zero registry");
        noteRegistry = INoteRegistryVault(_noteRegistry);
        atmVerifier = _atmVerifier;
        owner = msg.sender;
    }

    function setATMVerifier(address verifier) external onlyOwner { atmVerifier = verifier; }

    // Digital -> Physical: ATM calls after user sent digital GEN to vault.
    // No wallet stored for note - bearer.
    function issueBearer(bytes32 serial, uint256 denomination, bytes32 vaultId, INoteRegistryVault.Metadata calldata note)
        external
        onlyATMVerifier
    {
        require(!redeemed[serial], "Vault: serial used");
        require(denomination == 1 || denomination == 5 || denomination == 20 || denomination == 100, "Vault: bad denom");
        serialDenomination[serial] = denomination;
        serialVaultId[serial] = vaultId;
        noteRegistry.issue(serial, denomination, vaultId, note);
        emit BearerIssued(serial, denomination, vaultId);
    }

    // Physical -> Digital: deposits may be sent to any wallet. The ATM verifier
    // enforces any jurisdictional identity requirement before calling this method.
    function depositBearer(bytes32 serial, address toWallet) external onlyATMVerifier returns (uint256 denomination) {
        require(!redeemed[serial], "Vault: already redeemed");
        require(toWallet != address(0), "Vault: zero wallet");
        denomination = serialDenomination[serial];
        require(denomination > 0, "Vault: unknown serial");
        redeemed[serial] = true;
        emit BearerDeposited(serial, toWallet, denomination);
        return denomination;
    }

    function recordScan(bytes32 serial, bytes32 atmSignature, bytes32 location, uint16 condition)
        external
        onlyATMVerifier
    {
        noteRegistry.recordScan(serial, atmSignature, uint64(block.timestamp), location, condition);
        emit BearerScanRecorded(serial, atmSignature);
    }

    function isRedeemable(bytes32 serial) external view returns (bool) {
        return serialDenomination[serial] > 0 && !redeemed[serial];
    }
}
