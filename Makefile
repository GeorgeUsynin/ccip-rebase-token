-include .env

.PHONY: all test clean deploy fund help install snapshot format anvil 

DEFAULT_ANVIL_KEY := 0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80

all:; clean remove install update build

# Clean the repo
clean  :; forge clean

# Remove modules
remove :; rm -rf .gitmodules && rm -rf .git/modules/* && rm -rf lib && touch .gitmodules && git add . && git commit -m "modules"

# fix this
install :; forge install cyfrin/foundry-devops && forge install smartcontractkit/chainlink-local && forge install smartcontractkit/ccip && $ forge install OpenZeppelin/openzeppelin-contracts

# Update Dependencies
update:; forge update

build:; forge build

test :; forge test 

snapshot :; forge snapshot

format :; forge fmt

NETWORK_ARGS := --rpc-url http://localhost:8545 --private-key $(DEFAULT_ANVIL_KEY) --broadcast

ifeq ($(findstring --network sepolia,$(ARGS)),--network sepolia)
	NETWORK_ARGS := --rpc-url $(SEPOLIA_RPC_URL) --account account_sepolia --broadcast --verify --etherscan-api-key $(ETHERSCAN_API_KEY) -vvvv
endif

ifeq ($(findstring --network arbitrum sepolia,$(ARGS)),--network arbitrum sepolia)
	NETWORK_ARGS := --rpc-url $(ARB_SEPOLIA_RPC_URL) --account account_sepolia --broadcast --verify --etherscan-api-key $(ETHERSCAN_API_KEY) -vvvv
endif

RPC_URL := $(shell set -- $(NETWORK_ARGS); \
	while [ "$$1" ]; do \
		if [ "$$1" = "--rpc-url" ]; then echo $$2; break; fi; \
		shift; \
	done)
CURRENT_CHAIN_ID := $(shell cast chain-id --rpc-url $(RPC_URL))

# Commands
# Example:
# make deployTokenAndPool ARGS="--network sepolia"
deployTokenAndPool:
	@forge script script/Deployer.s.sol:TokenAndPoolDeployer $(NETWORK_ARGS)

# Example:
# make deployVault ARGS="--network arbitrum sepolia"
deployVault:
	@forge script script/Deployer.s.sol:VaultDeployer $(NETWORK_ARGS)

# make depositVault AMOUNT=0.00003
depositVault:
ifndef AMOUNT
	$(error AMOUNT is not set. Example: make depositVault AMOUNT=0.00003)
endif
	@echo "Depositing $(AMOUNT) ETH to vault on Ethereum Sepolia"
	@ETH_AMOUNT=$(shell cast parse-units $(AMOUNT)) ; \
	forge script script/DepositETHScript.s.sol:DepositETHScript \
		--sig "run(uint256)" $$ETH_AMOUNT \
		--rpc-url $(SEPOLIA_RPC_URL) \
		--account account_sepolia \
		--broadcast

# Example:
# make configurePool TARGET_CHAIN_ID=421614 ARGS="--network sepolia"
configurePool:
ifndef TARGET_CHAIN_ID
	$(error TARGET_CHAIN_ID is not set. Example: make configurePool TARGET_CHAIN_ID=11155111)
endif
	@echo "Configuring pool for targetChainId=$(TARGET_CHAIN_ID) on chainId=$(CURRENT_CHAIN_ID)"
	@forge script script/ConfigurePool.s.sol:ConfigurePool \
	--sig "run(uint256,bool,uint128,uint128,bool,uint128,uint128)" \
	$(TARGET_CHAIN_ID) \
	false \
	0 \
	0 \
	false \
	0 \
	0 \
	$(NETWORK_ARGS)

# Example:
# make bridgeTokens TARGET_CHAIN_ID=421614 RECEIVER=0x4b2CA5313457994993a38dBfECae7862940c884f AMOUNT=0.0002 ARGS="--network sepolia"
bridgeTokens:
ifndef TARGET_CHAIN_ID
	$(error TARGET_CHAIN_ID is not set. Example: make bridgeTokens TARGET_CHAIN_ID=11155111 RECEIVER=0x... AMOUNT=1000000000000000000 NETWORK=sepolia)
endif
ifndef RECEIVER
	$(error RECEIVER is not set)
endif
ifndef AMOUNT
	$(error AMOUNT is not set)
endif
	@echo "Bridging $(AMOUNT) tokens to targetChainId=$(TARGET_CHAIN_ID) on chainId=$(CURRENT_CHAIN_ID)"
	@TOKEN_AMOUNT=$(shell cast parse-units $(AMOUNT)) ; \
	forge script script/BridgeTokens.s.sol:BridgeTokens \
	--sig "run(uint256,address,uint256)" $(TARGET_CHAIN_ID) $(RECEIVER) $$TOKEN_AMOUNT $(NETWORK_ARGS)


