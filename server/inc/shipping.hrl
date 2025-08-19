%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2018, liwl
%%% @doc
%%% 联盟远航
%%% @end
%%% Created : 22 Jun 2018 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------

%% 版本号
-define(shipping_ver, 3).                 % 联盟远航版本号
-define(shipping_order_ver, 1).           % 订单版本号

%% 订单状态
-define(shipping_order_status_none, 1).   % 待执行
-define(shipping_order_status_doing, 2).  % 正在执行
-define(shipping_order_status_reward, 3). % 待领取

%% 订单品质
-define(shipping_order_quality_white, 0).
-define(shipping_order_quality_green, 1).
-define(shipping_order_quality_blue, 2).
-define(shipping_order_quality_purple, 3).
-define(shipping_order_quality_orange, 4).
-define(shipping_order_quality_red, 5).


%% 远航角色数据
-record(m_shipping, {
    %% 版本号
    ver = ?shipping_ver
    %% 今日免费刷新次数
    ,free_times = 0
    %% 今日钻石刷新次数(包含了道具刷新次数)
    ,coin_times = 0
    %% 今日刷新总次数
    ,day_times = 0
    %% 刷新总次数
    ,all_times = 0
    %% 下一订单ID
    , next_order_id = 1
    %% 未领取的订单
    ,free_list = []
    %% 进行的订单
    ,do_list = []
    %% 各个订单是在第几次刷新抽取
    ,apear_list = []
    %% 今日订单id抽中几次[{rand_id, count}], 0点清空
    ,rand_counts = []
}).

%% 订单
-record(shipping_order, {
    %% 版本号
    ver = ?shipping_order_ver
    %% 订单ID
    , order_id
    %% 订单基础ID
    , order_bid = 0
    %% 订单状态
    , status = ?shipping_order_status_none
    %% 结束时间
    , end_time = 0
    %% 派遣英雄ID
    , assign_ids = []
}).
