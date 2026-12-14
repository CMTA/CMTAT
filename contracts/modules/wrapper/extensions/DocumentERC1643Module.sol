// SPDX-License-Identifier: MPL-2.0

pragma solidity ^0.8.24;

import {Initializable} from "@openzeppelin/contracts/proxy/utils/Initializable.sol";
import {IERC1643} from "../../../interfaces/tokenization/draft-IERC1643.sol";

/**
 * @title DocumentERC1643 module
 * @dev In-contract ERC-1643 document management.
 */
abstract contract DocumentERC1643Module is Initializable, IERC1643 {
    bytes32 public constant DOCUMENT_ROLE = keccak256("DOCUMENT_ROLE");
    // ERC-7201 slot as deployed in v3.3.0. It is NOT erc7201("CMTAT.storage.DocumentERC1643Module")
    // (that would be 0x105ec99312171da7d0855ccbc168a505e8ff4d7173a202852970008b9f65b600), so it stays a literal:
    // replacing it with the builtin would move the documents of every deployed proxy.
    bytes32 private constant DocumentERC1643ModuleStorageLocation = 0x24fbb1cf6345ced60d5278ef6f68f4f7576fd9068704b4c8f1eec8f0bbd8a200;

    struct DocumentERC1643ModuleStorage {
        mapping(bytes32 => Document) _documents;
        mapping(bytes32 => uint256) _documentKey;
        bytes32[] _documentNames;
    }

    modifier onlyDocumentManager() {
        _authorizeDocumentManagement();
        _;
    }

    function getDocument(bytes32 name) public view virtual override returns (string memory uri, bytes32 documentHash, uint256 lastModified) {
        Document storage document = _getDocumentERC1643ModuleStorage()._documents[name];
        return (document.uri, document.documentHash, document.lastModified);
    }

    function getAllDocuments() public view virtual override returns (bytes32[] memory documentNames_) {
        return _getDocumentERC1643ModuleStorage()._documentNames;
    }

    function setDocument(bytes32 name, string calldata uri, bytes32 documentHash) public virtual override onlyDocumentManager {
        require(name != bytes32(0), ERC1643InvalidName());
        DocumentERC1643ModuleStorage storage $ = _getDocumentERC1643ModuleStorage();
        Document storage document = $._documents[name];
        document.uri = uri;
        document.documentHash = documentHash;
        document.lastModified = block.timestamp;

        if ($._documentKey[name] == 0) {
            $._documentNames.push(name);
            $._documentKey[name] = $._documentNames.length;
        }

        emit DocumentUpdated(name, uri, documentHash);
    }

    function removeDocument(bytes32 name) public virtual override onlyDocumentManager {
        DocumentERC1643ModuleStorage storage $ = _getDocumentERC1643ModuleStorage();
        uint256 key = $._documentKey[name];
        require(key != 0, ERC1643MissingDocument());

        Document memory document = $._documents[name];
        uint256 index = key - 1;
        uint256 lastIndex = $._documentNames.length - 1;

        if (index != lastIndex) {
            bytes32 movedName = $._documentNames[lastIndex];
            $._documentNames[index] = movedName;
            $._documentKey[movedName] = key;
        }

        $._documentNames.pop();
        delete $._documents[name];
        delete $._documentKey[name];

        emit DocumentRemoved(name, document.uri, document.documentHash);
    }

    function _authorizeDocumentManagement() internal virtual;

    function _getDocumentERC1643ModuleStorage() private pure returns (DocumentERC1643ModuleStorage storage $) {
        assembly {
            $.slot := DocumentERC1643ModuleStorageLocation
        }
    }
}
