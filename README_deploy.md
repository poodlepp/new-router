## 部署&配置过程

**测试case**
> 部分case为本地测试，部分case为vm.createSelectFork
- 测试单个方法
forge test --match-test "testAllocationBonus_04()" -vvvvv
- 测试单个文件
forge test --match-contract FeeManagerTest -vvvvv
- 测试全部cases
forge test

**tenderly测试**
- 部署
```solidity
forge script script/DeployTenderly.s.sol:DeployContract -vvvvv \
 --rpc-url $TENDERLY_VIRTUAL_TESTNET_RPC \
 --broadcast \
 --slow \
 --verify \
 --etherscan-api-key $TENDERLY_ACCESS_KEY \
 --verifier-url $TENDERLY_VERIFIER_URL
```
- 配置
```solidity
 forge script script/DeployTenderly.s.sol:InteractionConfig -vvvvv \
     --rpc-url $TENDERLY_VIRTUAL_TESTNET_RPC \
     --broadcast \
     --slow
```
- bnb swap cake
```solidity
  forge script script/DeployTenderly.s.sol:InteractionSwapCake -vvvvv \
     --rpc-url $TENDERLY_VIRTUAL_TESTNET_RPC \
     --broadcast \
     --slow
```
- bnb swap link
```solidity
  forge script script/DeployTenderly.s.sol:InteractionSwapLink -vvvvv \
     --rpc-url $TENDERLY_VIRTUAL_TESTNET_RPC \
     --broadcast \
     --slow
 ```

**mainnet**
tenderly中配置与mainnet一致，可以用于mainnet bsc部署；
testnet配置不同，需要调整参数后部署。（待完善）


**todos**
- chainlink  automation
  - custom logic tasks
    - start new plan
    - owner claim balance
- upgrade
- rechargeRewardPool  操作人限制？
  - claimRewardPoolMulti 目前设定为feeController 不一定是owner
  - 因为 可能由keeper触发