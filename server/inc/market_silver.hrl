%%%-------------------------------------------------------------------
%%% @author liwl <liwl@syg.com>
%%% @copyright (C) 2015, liwl
%%% @doc
%%%   银币仙市
%%% @end
%%% Created : 16 Apr 2015 by liwl <liwl@syg.com>
%%%-------------------------------------------------------------------
-define(m_market_silver_ver, 1).                % 版本号
-define(market_silver_shop_ver, 1).             % 小店版本号
-define(market_silver_shop_cell_ver, 1).        % 摊位版本号
-define(market_silver_price_ver, 1).            % 商品价格版本号

-define(market_silver_antique, 1).                  % 古董

%% 价格联动类型
-define(market_silver_price_ge_pre, 0).          % 不低于前置
-define(market_silver_price_mutil_pre, 1).       % 前置倍数

-define(market_silver_types,                    % 商品类型集合
        [?market_silver_antique
        ]
       ).

%% 物品属性枚举
-define(market_silver_item_step, 1).            % 物品品阶

%% 银币仙市角色数据
-record(m_market_silver, {
            %% 版版本号
            ver = ?m_market_silver_ver
            %% 刷新时间
            , refresh_time = 0
            %% 是否第一次上架
            , is_first_on_sale = 1
            %% 刷新物品{Type,[#market_silver_refresh{}]}
            , refresh = []
           }
       ).

%% 小店
-record(market_silver_shop, {
            %% 商店版本号
            ver = ?market_silver_shop_ver
            %% 摊主Id
            , rid
            %% 最大摊位编号
            , max_cell_id = 0
            %% 空余摊位
            , free_ids = []
            %% 摊位商品数据[#market_silver_shop_cell{}]
            , cells = []
            %% 摊主名称
            , name = ""
            %% 摊主Pid
            , pid
            %% 上次登出时间
            , last_logout = 0
           }
       ).

%% 小店摊位
-record(market_silver_shop_cell, {
            %% 版本号
            ver = ?market_silver_shop_cell_ver
            %% 摊位编号
            , cell_id = 0
            %% 商品（物品）基础Id
            , item_base_id = 0
            %% 商品数量
            , num = 0
            %% 物品属性
            , item_attrs = []
            %% 商品上架价格
            , price = 0
            %% 超时时间
            , expiry = 0
            %% 售出数量
            , sold_num = 0
            %% 状态
            , status = 0
            %% 价格随机波动±5%后的出售价格
            , system_price = 0
            %% 上架百分比
            , percent = 100
            %% 上架时间
            , sale_time = 0
           }
       ).

%% 商品价格表
-record(market_silver_price, {
            %% 版本号
            ver = ?market_silver_price_ver
            %% 商品（物品）基础Id
            , item_base_id = 0
            %% 商品基础价格
            , price = 0
            %% 卖家列表([{role.id, cell_id}])
            , sellers = []
            %% 成交价格列表(当日成交价格)
            , deal_price = []
            %% 系统需求
            , recover_num = 0
            %% 每日回购数量
            , day_recover = 0
            %% 每日快捷购买数量
            , day_auto = 0
            %% 额外数据
            , ext = []
           }
       ).

%% 刷新数据结构
-record(market_silver_refresh, {
            %% 刷新编号
            id = 0
            %% 商品（物品）基础Id
            , item_base_id = 0
            %% 商品数量
            , num = 0
            %% 物品属性
            , item_attrs = []
            %% 商品价格
            , price = 0
            %% 卖家摊位Id
            , cell_id = 0
            %% 卖家Id, {id, platform, zone_id}
            , seller_id
            %% 物品状态
            , status = 0
           }
       ).

%% 仙市商品数据
-record(market_silver_item_data, {
            %% 物品基础Id
            base_id = 0
            %% 商品类型
            , type = 0
            %% 品阶
            , step = 0
            %% 职业
            , classes = 0
            %% 等级下界
            , min_lev = 0
            %% 等级上界
            , max_lev = 0
            %% 是否系统生成
            , is_system = 1
            %% 任务道具
            , is_quest_need = 0
            %% 默认价格
            , def_price = 0
            %% 价格下界
            , min_price = 0
            %% 价格上界
            , max_price = 0
            %% 货币类型
            , gain_label = coin
            %% 限制等级(用于限制购买等级)
            , open_lev = 0
            %% 前置价格物品
            , pre_base_id = 0
            %% 前置价格百分比
            , pre_pcnt = 1000
            %% 组
            , group = 0
            %% 组序号
            , group_id = 0
            %% 更新日期
            , update_time
            %% 价格联动类型(默认为“不低于前置”)
            , chain_type = ?market_silver_price_ge_pre
            %% 修复价格
            , fix_price = 0
            %% 系统生成权重
            , make_pcnt = 1000
            %% 随机出现数量
            , rand_num = {1,1}
         }
       ).

%% 银币仙市提现数据结构
-record(market_silver_draw_item, {
            %% 提现摊位Id
            cell_id = 0
            %% 道具基础Id
            , base_id = 0
            %% 提现道具数量
            , num = 0
            %% 剩余数量
            , rest = 0
            %% 提现价格
            , price = 0
            %% 上架时的价格百分比
            , pcnt = 0
            %% 提现道具属性
            , attrs = []
           }
       ).
