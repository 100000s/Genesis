// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

contract GenesisNoteRegistry {
    uint256 public constant UNIT = 1e18;

    mapping(uint256 => bool) public denominationAllowed;
    mapping(bytes32 => bool) public issued;
    mapping(bytes32 => bytes32) public replacedBy;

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

    mapping(bytes32 => Metadata) public metadata;
    address public owner;
    address public atmIssuer;

    event NoteIssued(bytes32 indexed serial, uint256 denomination, bytes32 vaultId);
    event NoteReplaced(bytes32 indexed oldSerial, bytes32 indexed newSerial);
    event OwnerTransferred(address indexed oldOwner, address indexed newOwner);
    event ATMIssuerUpdated(address indexed issuer, bool enabled);

    modifier onlyOwner() {
        require(msg.sender == owner, "GenesisNoteRegistry: owner only");
        _;
    }

    modifier onlyOwnerOrATM() {
        require(msg.sender == owner || msg.sender == atmIssuer, "NoteRegistry: owner/ATM only");
        _;
    }

    constructor() {
        owner = msg.sender;
        denominationAllowed[1] = true;
        denominationAllowed[5] = true;
        denominationAllowed[20] = true;
        denominationAllowed[100] = true;
    }

    function transferOwnership(address newOwner) external onlyOwner {
        require(newOwner != address(0), "NoteRegistry: zero owner");
        emit OwnerTransferred(owner, newOwner);
        owner = newOwner;
    }

    function setATMIssuer(address issuer, bool enabled) external onlyOwner {
        require(issuer != address(0), "NoteRegistry: zero issuer");
        atmIssuer = enabled ? issuer : address(0);
        emit ATMIssuerUpdated(issuer, enabled);
    }

    function issue(bytes32 serial, uint256 denomination, bytes32 vaultId, Metadata calldata note)
        external
        onlyOwnerOrATM
    {
        require(denominationAllowed[denomination] && !issued[serial], "GenesisNoteRegistry: invalid note");
        issued[serial] = true;
        metadata[serial] = Metadata({
            denomination: denomination,
            vaultId: vaultId,
            designVersion: note.designVersion,
            controllerSignature: note.controllerSignature,
            issuerSignature: note.issuerSignature,
            issuedAt: uint64(block.timestamp),
            origin: note.origin,
            atmSignature: note.atmSignature,
            lastScanAt: note.lastScanAt,
            lastScanLocation: note.lastScanLocation,
            conditionScore: note.conditionScore,
            noteHash: note.noteHash
        });
        emit NoteIssued(serial, denomination, vaultId);
    }

    function recordScan(bytes32 serial, bytes32 atmSignature, uint64 scanAt, bytes32 location, uint16 conditionScore)
        external
        onlyOwnerOrATM
    {
        require(issued[serial], "GenesisNoteRegistry: unknown note");
        Metadata storage note = metadata[serial];
        note.atmSignature = atmSignature;
        note.lastScanAt = scanAt;
        note.lastScanLocation = location;
        note.conditionScore = conditionScore;
    }

    function replace(bytes32 oldSerial, bytes32 newSerial) external onlyOwnerOrATM {
        require(issued[oldSerial] && !issued[newSerial], "GenesisNoteRegistry: invalid replacement");
        issued[newSerial] = true;
        replacedBy[oldSerial] = newSerial;
        emit NoteReplaced(oldSerial, newSerial);
    }
}
