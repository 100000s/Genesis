// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface IWorldIDRouter {
    function verifyProof(
        uint256 root,
        uint256 groupId,
        uint256 signalHash,
        uint256 nullifierHash,
        uint256 externalNullifierHash,
        uint256[8] calldata proof
    ) external view;
}

contract WorldIDAdapter {
    IWorldIDRouter public immutable worldRouter;
    uint256 public immutable GROUP_ID = 1;
    address public owner;
    bytes32 public constant WORLD_ID_CREDENTIAL = keccak256("WORLD_ID_ORB");
    bytes32 public constant WORLD_IDENTITY_TYPE = keccak256("Identity");

    event WorldVerified(address indexed user, uint256 indexed nullifierHash);

    constructor(address _worldRouter) {
        require(_worldRouter != address(0), "Adapter: zero router");
        worldRouter = IWorldIDRouter(_worldRouter);
        owner = msg.sender;
    }

    struct WorldProof {
        uint256 root;
        uint256 signalHash;
        uint256 nullifierHash;
        uint256 externalNullifierHash;
        uint256[8] proof;
    }

    function _decode(bytes calldata zkProof) internal pure returns (WorldProof memory p) {
        (p.root, p.signalHash, p.nullifierHash, p.externalNullifierHash, p.proof) =
            abi.decode(zkProof, (uint256, uint256, uint256, uint256, uint256[8]));
    }

    function _verifyWorld(WorldProof memory p) internal view returns (bool) {
        try worldRouter.verifyProof(
            p.root,
            GROUP_ID,
            p.signalHash,
            p.nullifierHash,
            p.externalNullifierHash,
            p.proof
        ) {
            return true;
        } catch {
            return false;
        }
    }

    // GenesisIdentityRegistry.verifyProof(proof, credentialType, nullifier)
    function verifyProof(bytes calldata proof, bytes32 credentialType, bytes32 nullifier) external view returns (bool) {
        if (credentialType != WORLD_ID_CREDENTIAL && credentialType != WORLD_IDENTITY_TYPE) return false;
        WorldProof memory p = _decode(proof);
        if (bytes32(p.nullifierHash) != nullifier) return false;
        return _verifyWorld(p);
    }

    // GenesisEscrow.verifyAttestationProof(user, credentialType, zkProof)
    function verifyAttestationProof(address user, bytes32 credentialType, bytes calldata zkProof) external view returns (bool) {
        if (credentialType != WORLD_ID_CREDENTIAL) return false;
        WorldProof memory p = _decode(zkProof);
        if (p.signalHash != uint256(keccak256(abi.encodePacked(user, credentialType)))) return false;
        return _verifyWorld(p);
    }
}
