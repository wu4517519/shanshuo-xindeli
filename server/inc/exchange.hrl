%%----------------------------------------------------
%% exchange 兑换商店结构定义
%%
%% @author liuwenqiang
%%----------------------------------------------------

-define(M_EXCHANGE_VER, 3).  %% 神秘商城版本
-define(exchange_expire_gift_ver, 1). %% 商城时效礼包版本号
-define(exchange_other, 1). %% 积分商城版本号

%% 商品类型
-define(exchange_goods_type_none, 0).           % 默认类型
-define(exchange_goods_type_gift_expire, 1).    % 特惠限时礼包

%% 商品附加数据
-define(exchange_goods_ext_day_count, 1).       % 天购买数量
-define(exchange_goods_ext_week_count, 2).      % 周购买数量
-define(exchange_goods_ext_month_count, 3).     % 月购买数量
-define(exchange_goods_ext_gift_expire, 4).     % 特惠礼包失效时间
-define(exchange_goods_ext_role_count, 5).      % 玩家已购买数量

%% 商城类型
-define(exchange_gold_buy, 1).           % 钻石商城
-define(exchange_soul, 2).               % 神格商城
-define(exchange_mystery, 4).            % 杂货店
-define(exchange_arena, 6).         % 竞技商店
-define(exchange_skill, 9).              % 技能符石商店
-define(exchange_star, 15).              % 星命商城
-define(exchange_dial, 16).              % 探宝商城
-define(exchange_arena_cluster, 34).     % 跨服竞技场
-define(exchange_home, 43).              % 家园随机
-define(exchange_feather_exchange_hero, 51). % 圣羽-英雄商城
-define(exchange_feather_exchange_eqm, 52). % 圣羽-神装商城

%% 商城按刷新类型分类
-define(exchange_refs, [?exchange_soul, ?exchange_mystery, ?exchange_dial, ?exchange_skill, ?exchange_arena_cluster, ?exchange_home]).             % 有刷新时间配置的商城(神秘/神格/星命)

%% 商城购买弹提示框的类型
-define(exchange_buy_with_notice, [?exchange_feather_exchange_hero, ?exchange_feather_exchange_eqm]).      % 购买时弹通用获取物品界面的商城类型

-define(exchange_mall_def, exchange_data:get_const(mall_def)).   % 神秘商城初始格子数
-define(exchange_soul_def, exchange_data:get_const(soul_def)).   % 神格商城初始格子数
-define(exchange_dial_def, exchange_data:get_const(treasure_plaid)).   % 探宝商城初始格子数
-define(exchange_skill_def, 6).   % 技能商城初始格子数
-define(exchange_arena_cluster_def, exchange_data:get_const(cluster_commodity_num)).   %% 跨服商城初始格子
-define(exchange_home_def, 6).   % 家园初始格子数

%% 神秘商城
-record(exchange_ref, {
    type_type                    = 0             %% 商店类型;
    , lev                   = {0, 0}        %% 子类型;
    , type                  = 0             %% 类型;
    , order                  = 0            %% 位置;
    , item_bid              = 0             %% 物品编号
    , item_name             = <<>>          %% 物品名
    , item_num              = 0             %% 物品数量
    , pro                   = 0             %% 支付类型
    , price                 = 0             %% 价格
    , pay_type              = 0             %% 支付方式
    , has_buy               = 0             %% 已购数量
    , item_type             = 0             %% 物品类型
    , label                 = 0             %% 折扣标签
    , discount              = 0             %% 折扣价格
    , limit_count           = 0             %% 角色购买限制
    , assets_range          = {-1, 0}        %% 资产范围
    , pay_type2             = {0, 0}        %% 第二支付类型{pay_type, price}
    , flag                  = 1             %% 是否默认产出
    , item                  = []            %% 完整的#item{}
    , id                    = 0             %% 独立ID,用于记录若有限购的物品，刷新后仍保持限购
    , limit_day             = 0             %% 日限购
    , limit_week            = 0             %% 周限购
    , limit_month           = 0             %% 月限购
    , item_desc             = <<>>          %% 物品描述
}).


%% 兑换商店
-record(exchange_data, {
      type                  = 0              %% 商店类型;
    , type2                 = 0              %% 子类型;
    , id                    = 0              %% 编号;
    , item_bid              = 0              %% 物品编号
    , day                   = 0              %% 天数
    , item_name             = <<>>           %% 物品名
    , item_num              = 0              %% 物品数量
    , bind                  = 1              %% 是否绑定
    , pay_type              = 0              %% 支付类型
    , price                 = 0              %% 价格
    , limit_vip             = 0              %% VIP限制
    , limit_day             = 0              %% 每日限制
    , limit_week            = 0              %% 每周限制
    , limit_month           = 0              %% 每月限制
    , glev                  = 0              %% 联盟限制等级类型
    , lev                   = 0              %% 限制等级
    , is_partner            = 0              %% 是否是
    , goods_type = ?exchange_goods_type_none %% 商品类型
    , limit_count           = 0              %% 角色购买限制
    , label                 = 0              %% 折扣标签
    , discount              = 0              %% 折扣价格
    , limit_rank            = 0              %% 限制排名
    , buy_condit            = 0              %% 购买所需战力前五神装总评分条件
    , limit_soft            = 0              %% 舒适度限制
    , buy_stage             = 0              %% 圣夜奇境所需阶段
    , open_srv_timestamp    = 0              %% 开服时间戳决定是否限购（竞技商店）
    , arena_elite_lev       = 0              %% 段位限制
}).

%% 神秘商城数据
-record(m_shop, {
    ver                      = ?M_EXCHANGE_VER  %% 版本号
    , ref_time_list           = []              %% 自动重置时间 [{type, free_num, time}](类似神秘/神格商城策划配置刷新时间的在这)
    , items                   = []              %% 自动重置时间到点重置的数据 [{type, item_list}](非积分商城商品)
    , expire_list = []                          %% 已购买的商城时效礼包列表
    , extra = []                                %% 预留数据
}).
%% 积分商城
-record(exchange_other, {
            %% 版本号
            ver = ?exchange_other
            %% 商城类型
            , type              = 0
            %% 位置
            , pos               = 0
            %% 物品ID
            ,item_id
            %% 物品名
            ,itemname
            %% 物品数量
            ,item_num
            %% 价格
            ,price
            %% 支付类型
            ,pay_type
            %% 剩余购买次数
            , status = 0
           }
       ).

%% 时效礼包数据
-record(exchange_expire_gift, {
            %% 版本号
            ver = ?exchange_expire_gift_ver
            %% 商品Id
            , eid = 0
            %% 礼包base_id
            , base_id = 0
            %% 绑定
            , bind = 0
            %% 礼包数量
            , num = 0
            %% 超时时间
            , timeout = 0
            %% 奖励时间
            , reward_time = 0
           }
       ).

%% 积分商城基础数据
-record(exchange_data_other, {
        %% 等级区间
        lv = {1,999}
        %% 商城类型
        ,type
        %% 位置
        ,pos
        %% 物品ID
        ,item_id
        %% 物品名
        ,itemname
        %% 物品数量
        ,item_num
        %% 概率
        ,pro
        %% 价格
        ,price
        %% 支付类型
        ,pay_type
        %% 类型等级限制
        ,limit_lev = 0
        %% 每日购买限制
        ,limit_day = 1
        }
       ).
