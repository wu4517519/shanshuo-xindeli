%%%-------------------------------------------------------------------
%%% @author liwl <liwl@syg.com>
%%% @copyright (C) 2015, liwl
%%% @doc
%%%  金币仙市
%%% @end
%%% Created :  4 Jun 2015 by liwl <liwl@syg.com>
%%%-------------------------------------------------------------------
-define(market_role_ver, 1).

-record(m_market_gold, {
  %% 版本
  ver = ?market_role_ver
  %% 限购数据 [{item_id(商品id), count(已经购买的数据)}]
  ,limit_data = []
}).

%% 商品限购类型
-define(limit_none, 0).      % 无
-define(limit_day, 1).       % 日限购
-define(limit_week, 2).      % 周限购

%% 市场类型
-define(market_gold_all, 0).      %% 全部
-define(market_gold_skill, 1).    %% 技能
-define(market_gold_formation, 5). %% 阵法
-define(market_gold_break, 3).     %% 突破
-define(market_gold_other, 4).     %% 其他
-define(market_gold_high_skill, 2). %% 高级技能

%% 金币仙市物品配置数据结构
-record(market_gold_item_data, {
          id                                    :: pos_integer() % 物品编号
         , base_id                              :: pos_integer() % 物品ID（和item_data的物品基础ID一致）
         , catalg                               :: pos_integer() % 类别
         , init_price                           :: non_neg_integer() % 初始价格
         , init_stock                           :: non_neg_integer() % 初始库存
         , open_lev                             :: non_neg_integer() % 限制等级
         , max_price                            :: non_neg_integer() % 价格上限
         , min_price                            :: non_neg_integer() % 价格下限
         , limit_type                           :: pos_integer() % 限制类型
         , limit_num                            :: non_neg_integer() % 限购数
        }).

%% 金币仙市物品存储数据结构
-record(market_gold_item, {
          id                                    :: pos_integer() % 物品编号
         , base_id = 0                          :: pos_integer() % 物品ID
         , stock = 0                            :: non_neg_integer() % 当前库存
         , init_stock = 0                       :: non_neg_integer() % 当日起始库存
         , init_price = 0                       :: non_neg_integer() % 当日起始价格
         , def_price = 0                        :: non_neg_integer() % 初始配置价格
         , cur_price = 0                        :: non_neg_integer() % 当前价格
         , margin = 1000                        :: non_neg_integer() % 幅度(千位数)
         , margin_acc = 1000                    :: non_neg_integer() % 幅度累计(千位数)
        }
       ).

%% 金币仙市价格更新
-record(market_gold_change_item, {
          %% 物品基础Id
          base_id = 0                           :: pos_integer()
          %% 已更新列表
          , got_list = []                       :: list()
          %% 类别
          , catalg = 0                        :: pos_integer()
         }
       ).

%% 金币仙市价格数据结构
-record(market_gold_price, {
            %% 道具基础Id
            base_id = 0
            %% 价格计算类型
            , margin_type = 0
            %% 当天起始价格
            , init_price = 0
            %% 购买价格(单价)
            , buy_price = 0
            %% 当前幅度
            , margin = 0
           }
       ).


%% 金币仙市价格数据结构
-record(market_gold_limit_data, {
        id = 0
        ,min = 0
        ,max = 0
        ,num = 0
        ,is_show = 0
        ,type = 0
           }
       ).
