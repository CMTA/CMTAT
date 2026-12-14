// SPDX-License-Identifier: MIT

pragma solidity ^0.8.35;

import {IGetCCIPAdmin} from "../../../interfaces/technical/IGetCCIPAdmin.sol";
/**
 * @title Chainlink CCIP specific functions
 * @dev 
 *
 * Implement CCIP specific functions to make CMTAT compatible with Chainlink CCIP (CCT standard)
 * 
 */
abstract contract CCIPModule is IGetCCIPAdmin {
    /* ============ Error ============ */
    error CMTAT_CCIPModule_SameValue();
    bytes32 private constant CCIPModuleStorageLocation = bytes32(erc7201("CMTAT.storage.CCIPModule"));
 
    /* ==== ERC-7201 State Variables === */
    struct CCIPModuleStorage {
        /** 
        * @dev the CCIPAdmin can be used to register with the CCIP token admin registry, but has no other special powers,
        * and can only be transferred by calling setCCIPAdmin.
        */
        address  s_ccipAdmin;
    }

    /* ============ Modifier ============ */
    /// @dev Modifier to restrict access to the function setCCIPAdmin
    modifier onlyCCIPSetAdmin() {
        _authorizeCCIPSetAdmin();
        _;
    }

  /**
  * @notice Transfers the CCIPAdmin role to a new address
  * @dev only auhorised addresses (onlyCCIPSetAdmin) can call this function, NOT the current ccipAdmin, and 1-step ownership transfer is used.
  * @param newAdmin The address to transfer the CCIPAdmin role to. Setting to address(0) is a valid way to revoke
  * the role
  */ 
  function setCCIPAdmin(address newAdmin) public virtual onlyCCIPSetAdmin{
    CCIPModuleStorage storage $ = _getCCIPModuleStorage();
    address currentAdmin = $.s_ccipAdmin;
    require(newAdmin != currentAdmin, CMTAT_CCIPModule_SameValue());

    $.s_ccipAdmin = newAdmin;

    emit CCIPAdminTransferred(currentAdmin, newAdmin);
  }

  /**
  * Returns the current CCIPAdmin
  * @return The current CCIP admin address.
  */
  function getCCIPAdmin() public view virtual returns (address) {
    CCIPModuleStorage storage $ = _getCCIPModuleStorage();
    return $.s_ccipAdmin;
  }

  /*//////////////////////////////////////////////////////////////
                            INTERNAL/PRIVATE FUNCTIONS
  //////////////////////////////////////////////////////////////*/
  /* ==== Access Control ==== */
  function _authorizeCCIPSetAdmin() internal virtual;

  /* ============ ERC-7201 ============ */
  function _getCCIPModuleStorage() internal pure returns (CCIPModuleStorage storage $) {
        bytes32 location = CCIPModuleStorageLocation;
        assembly {
            $.slot := location
        }
    }
}
