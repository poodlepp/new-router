## 简要流程介绍

### 01 smart-router
- 从quoter，pool等合约中获取基础数据
- 通过算法计算出最优路径

### 02 universal-router
- 通过universal-router与pool进行交易
  - 为什么通过universal-router?
    - 将原生代币-包装代币转换，授权转账，permit2转账，transfer，等灵活的组装在一起
    - 灵活而强大
- 本次增加了对收益分成合约的支持
  - 在适合的位置插入收益分成逻辑，逻辑实现在 ”收益分成合约“

### 03 收益分成合约 FeeAllocation
- 用户交易时，会抽取手续费
  - 部分交给平台
  - 部分返点给parent介绍人
- 活动期间，根据用户交易额进行排名
  - 按照排名，比例进行奖励分配


## 详细流程介绍
- 准备阶段
  - 管理员创建合约
  - 管理员配置收费token
  - 管理员配置预言机
  - 管理员配置活动计划plan
- 手续费相关
  - 用户配置返利关系 （也可以管理员配置）
  - 用户交易，扣除手续费
  - 用户提取返点
  - 管理员提取平台返点
- 奖励池相关
  - 管理员提取奖励池tokens
  - 管理员充值奖励池
  - 用户提取奖励池tokens
- keeper相关
  - 自动进行活动切换（旧活动到期，新活动开启）
  - 平台返点自动提取至owner账户
  - 奖励池自动提取至owner账户


## 重点概念介绍
- 


## 合约接口介绍
- universal-router router合约
  - 增加Commands.RECORD_BALANCE
  - 增加Commands.REFERRAL
  - 另有详细说明
- FeeAllocation 收益分成合约
    
| func   | 是否前端使用 |    介绍 |
  | :----- | :--: | -------: |
  | receiveFee | - |  接收分配手续费，由router进行调用
  | claimUserBalanceMulti | 【前端】 |  用户/管理员提取返点 
  | claimUserRewardMulti | 【前端】 |   用户提取活动奖励
  | claimRewardPoolMulti | - |   管理员提取活动奖励
  | rechargeRewardPool | - |   管理员充值活动奖励
  | configToken | - |   token收费配置
  | unpackTokenConfig | - |   查询token收费配置
  | configParent | 【待定】 |  用户配置返点关系
  | manageParent | - |  管理员配置返点关系
  | addPlan | - | 添加活动
  | disablePlan | - | 取消未开启活动
  | startNewPlan | - | 切换活动
  | configFeed | - | 配置预言机
  | priceFeed | - | 查询预言机
  | checkPlanNeedUpdate | - | 查询是否需要更新活动
  | getRanking | 【前端】 | 查询排名
  | getSummary | 【前端】 | 查询用户交易累计额


  #### 部分合约接口abi介绍
  - claimUserBalanceMulti
    - function claimUserBalanceMulti(address[] calldata token) external {}
    - token: 提取的tokens数组
  - claimUserRewardMulti
    - function claimUserRewardMulti(address[] calldata token) external {}
    - token: 提取活动奖励的tokens数组
  - configParent 
    - function configParent(address parent) external returns (bool success)
    - parent: 返点上级（下级默认为msg.sender自己）
    - returns: 成功返回true,不能重复config
  - getRanking
    - function getRanking() public view returns (address[] memory ranks)
    - returns: 排名（有序）
  - getSummary
    - function getSummary(address user) external view returns (uint256)
    - user：查询用户地址

## universal-router 使用介绍【前端】
> universal-router 可以理解为通过multicall的形式，将各类动作组装，实现完整的swap流程，灵活而强大。
#### 重点用到的几种command动作：
  - V3_SWAP_EXACT_IN   
    - 通过v3 pool 进行swap
    - 参数1 address recipient;
    - 参数2 uint256 amountIn;
    - 参数3 uint256 amountOutMin;
    - 参数4 bytes path （形式照旧，类似：tokenA,fee,tokenB,fee,tokenC ...）
    - 参数5 bool payerIsUser;
  - V3_SWAP_EXACT_OUT   通过v3 pool 进行swap
  - V2_SWAP_EXACT_IN   通过v2 pool 进行swap
  - V2_SWAP_EXACT_OUT   通过v2 pool 进行swap
  - PERMIT2_PERMIT 
    - 此处为permit2授权，完整流程：
      - 用户approve permit2合约
      - universal-router中通过此command确认授权
      - swap相关command使用该授权
    - 参数1 struct PermitSingle  （token, amount ,过期时间，nonce等）
    - 参数2 bytes data  签名
  - WRAP_ETH 包装原生代币
    - 参数1 address recipient 目标地址
    - 参数2 uint256 amount
  - UNWRAP_WETH 反包装原生代币
    - 参数1 address recipient;
    - 参数2 uint256 amountMin;
  - RECORD_BALANCE 【新增类型】
    - 无法预先确定收费数量时使用
    - 参数1 address token  本次收费的token
    - 参数2 bool payerIsUser;
  - REFERRAL【新增类型】
    - 收费command，实际依赖FeeAllocation合约
    - 参数1 bool payerIsUser;
    - 参数2 address token;
    - 参数3 uint256 amount; 
      - 能预先确定收费数量的，传入交易额，不需要RECORD_BALANCE；
      - 不能预先确定的，使用RECORD_BALANCE配合，amount置空

  ####  特别参数说明  
   - recipient参数： 
     - address(1)代表sender， address(2)代表router，其他地址直接传值
   - payerIsUser  选择付款人
     - sender付款，选择true；一般来说permit2方式为true
     - router来付款，选择false；
       - 1 原生代币直接发送到router，router就可以直接进行付款
       - 2 token已经transfer给router，router也可以直接付款（这种一般不会出现）

#### 通过case举例说明：
> 背景 tokenA swap to tokenB
- exactIn + payByIn + tokenA是原生代币
  - tokenA数量确定，tokenB数量不确定，收费token：tokenA
  - 测试case： testManager_feeProcess_02
  - 涉及commands：
    - WRAP_ETH
    - V3_SWAP_EXACT_IN
    - REFERRAL
- exactIn + payByIn + tokenA是包装代币 + 用户提前transfer付款
  - 此种场景，一般不会出现
  - 测试case：testManager_feeProcess_03
  - 涉及commands:
    - V3_SWAP_EXACT_IN
    - REFERRAL
- exactIn + payByIn + tokenA是包装代币，tokenB原生代币 + permit2
  - 测试case：testManager_feeProcess_04
  - permit2方式
    - 需要提前进行approve给permit2合约
    - 需要签名，放入universal-router入参
  - 涉及commands:
    - PERMIT2_PERMIT
    - V3_SWAP_EXACT_IN
    - REFERRAL
    - UNWRAP_WETH
- exactIn + payByOut + tokenA是原生代币
  - 测试case：testManager_feeProcess_05
  - 涉及commands:
    - WRAP_ETH
    - RECORD_BALANCE
    - V3_SWAP_EXACT_IN
    - REFERRAL
    - SWEEP
- exactIn + payByOut + tokenA是包装代币 + 用户提前transfer付款
  - 此种场景，一般不会出现
  - 测试case：testManager_feeProcess_06
  - 涉及commands:
    - RECORD_BALANCE
    - V3_SWAP_EXACT_IN
    - REFERRAL
    - SWEEP
- exactIn + payByOut + tokenA是包装代币，tokenB原生代币 + permit2
  - 测试case：testManager_feeProcess_07
  - 涉及commands:
    - RECORD_BALANCE
    - PERMIT2_PERMIT
    - V3_SWAP_EXACT_IN
    - REFERRAL
    - UNWRAP_WETH
- 其他case待补充~~


## 测试case介绍
- FeeAllocation.t.sol **常规功能测试**
  - ownable相关测试
  - claim相关测试
  - configToken相关
  - configParent相关
  - manageParent相关
- FeeAllocationReceiveFee.e.sol  **receiveFee 重点测试**
  - 原生代币 转 包装代币付款
  - token包装代币付款
  - permit2 付款
- FeeSummary.t.sol  **活动计划管理**
  - 开启/关闭/切换  活动计划
  - 预言机管理
- FeeSummaryRanking.t.sol  **排名管理**
  - 排名管理
  - 预言机价格
- FeeMananger.t.sol 
  - **新增commands测试，集成测试，此文件为重中之重**
  - exactIn/exactOut
  - payByIn/payByOut
  - 原生代币/非原生代币
  - 授权转账/permit2
  - 以上条件组合出的各种场景
