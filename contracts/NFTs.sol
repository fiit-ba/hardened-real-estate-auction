// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC721/extensions/ERC721URIStorage.sol";

/// @title Property certificate NFT used by the measured auction baseline
/// @notice The token is an on-chain certificate handle, not a legally authoritative land-registry record.
/// @dev For a public deployment with controlled issuance use production/VerifiedPropertyNFT.sol.
contract NFTs is ERC721URIStorage {
    struct PropertyMetadata {
        string name;
        string URI;
        bytes32 propertyHash;
        bytes32 attestationHash;
        address verifier;
        uint256 mintedAt;
    }

    event Mint(
        uint256 indexed tokenId,
        address indexed owner,
        bytes32 indexed propertyHash,
        bytes32 attestationHash,
        address verifier
    );

    uint256 private nextTokenId;
    mapping(uint256 => PropertyMetadata) private metadataByTokenId;

    constructor() ERC721("Property Certificate NFT", "PCNFT") {}

    function mint(string memory name_, string memory uri_) external returns (uint256) {
        return mintWithAttestation(name_, uri_, bytes32(0), bytes32(0), address(0));
    }

    /// @notice Mints a certificate with hashes that can bind the token to external evidence.
    /// @dev This baseline function is permissionless for reproducibility. It must not be interpreted as legal issuance.
    function mintWithAttestation(
        string memory name_,
        string memory uri_,
        bytes32 propertyHash,
        bytes32 attestationHash,
        address verifier
    ) public returns (uint256) {
        uint256 tokenId = nextTokenId;
        nextTokenId += 1;

        metadataByTokenId[tokenId] = PropertyMetadata({
            name: name_,
            URI: uri_,
            propertyHash: propertyHash,
            attestationHash: attestationHash,
            verifier: verifier,
            mintedAt: block.timestamp
        });

        _safeMint(msg.sender, tokenId);
        _setTokenURI(tokenId, uri_);

        emit Mint(tokenId, msg.sender, propertyHash, attestationHash, verifier);
        return tokenId;
    }

    function propertyMetadata(uint256 tokenId) external view returns (PropertyMetadata memory) {
        require(_exists(tokenId), "NFT: nonexistent token");
        return metadataByTokenId[tokenId];
    }
}
