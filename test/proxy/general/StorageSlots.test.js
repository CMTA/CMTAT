const { expect } = require('chai')
const { ethers } = require('hardhat')
const {
  deployCMTATProxy,
  deployCMTATDebtEngineProxy,
  fixture,
  loadFixture
} = require('../../deploymentUtils')

/*
 * ERC-7201 storage slots, read back from a deployed proxy with eth_getStorageAt.
 *
 * The modules compute their slot with the `erc7201` builtin from the namespace written next to the
 * constant. Two deployed slots do not follow the `CMTAT.storage.<Module>` pattern and are pinned here,
 * so that aligning them with the other modules cannot silently move the storage of existing proxies:
 * - DebtEngineModule derives from "DebtEngineModule" (no "CMTAT.storage." prefix);
 * - DocumentERC1643Module is a fixed literal, not erc7201("CMTAT.storage.DocumentERC1643Module").
 * See the slot table in doc/technical/deployment.md.
 */

const coder = ethers.AbiCoder.defaultAbiCoder()

// keccak256(abi.encode(uint256(keccak256(namespace)) - 1)) & ~bytes32(uint256(0xff))
function erc7201 (namespace) {
  const inner = BigInt(ethers.id(namespace)) - 1n
  return BigInt(ethers.keccak256(coder.encode(['uint256'], [inner]))) & ~0xffn
}

function mappingSlot (key, slot) {
  return ethers.keccak256(coder.encode(['address', 'uint256'], [key, slot]))
}

// Storage word of a string shorter than 32 bytes: data left-aligned, length * 2 in the last byte
function shortString (value) {
  const bytes = ethers.toUtf8Bytes(value)
  const word = new Uint8Array(32)
  word.set(bytes)
  word[31] = bytes.length * 2
  return ethers.hexlify(word)
}

function word (value) {
  return ethers.toBeHex(value, 32)
}

const DOCUMENT_ERC1643_MODULE_SLOT =
  0x24fbb1cf6345ced60d5278ef6f68f4f7576fd9068704b4c8f1eec8f0bbd8a200n

describe('ERC-7201 storage slots - Proxy', function () {
  context('Standard', function () {
    beforeEach(async function () {
      Object.assign(this, await loadFixture(fixture))
      this.cmtat = await deployCMTATProxy(
        this._.address,
        this.admin.address,
        this.deployerAddress.address
      )
      this.read = (slot) => ethers.provider.getStorage(this.cmtat.target, slot)
    })

    it('testERC20BaseModuleSlot', async function () {
      const slot = erc7201('CMTAT.storage.ERC20BaseModule')
      expect(await this.read(slot)).to.equal(word(await this.cmtat.decimals()))
    })

    it('testTokenAttributeModuleSlot', async function () {
      const slot = erc7201('CMTAT.storage.TokenAttributeModule')
      expect(await this.read(slot)).to.equal(shortString(await this.cmtat.name()))
      expect(await this.read(slot + 1n)).to.equal(
        shortString(await this.cmtat.symbol())
      )
    })

    it('testExtraInformationModuleSlot', async function () {
      const slot = erc7201('CMTAT.storage.ExtraInformationModule')
      expect(await this.read(slot)).to.equal(
        shortString(await this.cmtat.tokenId())
      )
    })

    it('testPauseModuleSlot', async function () {
      const slot = erc7201('CMTAT.storage.PauseModule')
      expect(await this.read(slot)).to.equal(word(0))
      await this.cmtat.connect(this.admin).pause()
      await this.cmtat.connect(this.admin).deactivateContract()
      expect(await this.read(slot)).to.equal(word(1))
    })

    it('testEnforcementModuleSlot', async function () {
      const slot = mappingSlot(
        this.address1.address,
        erc7201('CMTAT.storage.EnforcementModuleInternal')
      )
      expect(await this.read(slot)).to.equal(word(0))
      await this.cmtat
        .connect(this.admin)
        .setAddressFrozen(this.address1.address, true)
      expect(await this.read(slot)).to.equal(word(1))
    })

    it('testERC20EnforcementModuleSlot', async function () {
      const slot = mappingSlot(
        this.address1.address,
        erc7201('CMTAT.storage.ERC20EnforcementModule')
      )
      await this.cmtat.connect(this.admin).mint(this.address1.address, 100n)
      await this.cmtat
        .connect(this.admin)
        .freezePartialTokens(this.address1.address, 10n)
      expect(await this.read(slot)).to.equal(word(10))
    })

    it('testDocumentERC1643ModuleSlot', async function () {
      // The deployed slot is a literal that does not derive from the module's namespace
      const derived = erc7201('CMTAT.storage.DocumentERC1643Module')
      expect(DOCUMENT_ERC1643_MODULE_SLOT).to.not.equal(derived)
      await this.cmtat
        .connect(this.admin)
        .setDocument(
          ethers.encodeBytes32String('prospectus'),
          'https://example.com/prospectus',
          ethers.id('prospectus')
        )
      // _documentNames.length is the third field of DocumentERC1643ModuleStorage
      expect(await this.read(DOCUMENT_ERC1643_MODULE_SLOT + 2n)).to.equal(
        word(1)
      )
      expect(await this.read(derived + 2n)).to.equal(word(0))
    })
  })

  context('DebtEngine', function () {
    beforeEach(async function () {
      Object.assign(this, await loadFixture(fixture))
      this.cmtat = await deployCMTATDebtEngineProxy(
        this._.address,
        this.admin.address,
        this.deployerAddress.address
      )
      this.debtEngineMock = await ethers.deployContract('DebtEngineMock')
      this.read = (slot) => ethers.provider.getStorage(this.cmtat.target, slot)
    })

    it('testDebtEngineModuleSlot', async function () {
      // The deployed namespace has no "CMTAT.storage." prefix
      const slot = erc7201('DebtEngineModule')
      expect(await this.read(slot)).to.equal(word(0))
      await this.cmtat
        .connect(this.admin)
        .setDebtEngine(this.debtEngineMock.target)
      expect(await this.read(slot)).to.equal(word(this.debtEngineMock.target))
      expect(await this.read(erc7201('CMTAT.storage.DebtEngineModule'))).to.equal(
        word(0)
      )
    })
  })
})
