// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/AccessControl.sol";
import "@openzeppelin/contracts/token/ERC721/extensions/ERC721URIStorage.sol";

/// @title Issuer-controlled property certificate profile
/// @notice Demonstrates how a registry/notary/verifier can control certificate issuance without storing PII on-chain.
contract VerifiedPropertyNFT is ERC721URIStorage, AccessControl {
    bytes32 public constant ISSUER_ROLE = keccak256("ISSUER_ROLE");

    struct PropertyMetadata {
        bytes32 propertyHash;
        bytes32 attestationHash;
        address issuer;
        uint256 mintedAt;
    }

    uint256 private nextTokenId;
    mapping(uint256 => PropertyMetadata) private metadataByTokenId;

    event CertificateMinted(
        uint256 indexed tokenId,
        address indexed owner,
        address indexed issuer,
        bytes32 propertyHash,
        bytes32 attestationHash
    );

    constructor() ERC721("Verified Property Certificate", "VPC") {
        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
        _grantRole(ISSUER_ROLE, msg.sender);
    }

    function mintWithAttestation(
        address to,
        string calldata uri,
        bytes32 propertyHash,
        bytes32 attestationHash
    ) external onlyRole(ISSUER_ROLE) returns (uint256 tokenId) {
        require(to != address(0), "Invalid recipient");
        require(propertyHash != bytes32(0), "Property hash required");
        require(attestationHash != bytes32(0), "Attestation hash required");

        tokenId = nextTokenId++;
        metadataByTokenId[tokenId] = PropertyMetadata({
            propertyHash: propertyHash,
            attestationHash: attestationHash,
            issuer: msg.sender,
            mintedAt: block.timestamp
        });

        _safeMint(to, tokenId);
        _setTokenURI(tokenId, uri);
        emit CertificateMinted(tokenId, to, msg.sender, propertyHash, attestationHash);
    }

    function propertyMetadata(uint256 tokenId) external view returns (PropertyMetadata memory) {
        require(_exists(tokenId), "NFT: nonexistent token");
        return metadataByTokenId[tokenId];
    }

    function supportsInterface(bytes4 interfaceId)
        public
        view
        override(ERC721URIStorage, AccessControl)
        returns (bool)
    {
        return super.supportsInterface(interfaceId);
    }
}
