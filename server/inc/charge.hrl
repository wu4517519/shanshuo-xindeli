%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2017, liwl
%%% @doc
%%% 充值
%%% @end
%%% Created : 25 Jul 2017 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------

%% 版本号
-define(charge_ver, 9).

%% 充值类型
-define(charge_type_normal, 0).                 % 普通充值
-define(charge_type_month_card, 1).             % 月卡
-define(charge_type_invest, 2).                 % 投资计划
-define(charge_type_buy, 3).                    % 直购

%% 首充礼包状态
-define(charge_first_gift_def, 0).              % 未领取
-define(charge_first_gift_take, 1).             % 可领取
-define(charge_first_gift_gain, 2).             % 已领取

%% 三倍返利状态
-define(triple_rebate_status_none, 0).        % 不可领取
-define(triple_rebate_status_reward, 1).      % 可领取
-define(triple_rebate_status_gain, 2).        % 已领取

-define(charge_id_month_card1, 1).  %% 1类月卡
-define(charge_id_month_card2, 2).  %% 2类月卡

-define(first_charge_ver, 2).    %% 当前首充版本
-define(first_charge_ver2, 3).    %% 光系英雄首充版本 （需要注册时间满足条件）
-define(first_charge_ver4, 4).    %% 6元耶梦100利维坦首充版本 （需要注册时间满足条件）

-define(first_charge_choosen_gold, 60).  %% 自选英雄需要的钻石

-define(charge_gift_type_week, 1).  %% 周循环礼包
-define(charge_gift_type_month, 2). %% 月循环礼包

%% 角色充值信息
-record(m_charge, {
            %% 版本号
            ver = ?charge_ver
            %% 充值信息列表
            , charge_list = []
            %% 首充礼包状态
            , first_gift = []
            %% 三倍返利状态
            , triple_rebate_list = []
            %% 合服次数
            , merge_count = 0
            %% 合服前充值列表(用于记录之前充值量，重置当前充值列表还原首充双倍)
            , merge_charge_list = []
            %% 每日限购礼包状态
            , day_gift = []
            %% 每周礼包刷新时间
            , week_refresh = 0
            %% 每周礼包状态
            , week_gift = []
            %% 每月礼包刷新时间
            , month_refresh = 0
            %% 每周礼包状态
            , month_gift = []
            %% 每日首充状态{状态，今日累充}
            , day_first_gift = {0, 0}
            %% 当前首充版本
            , first_gift_ver = 0
            %% 首充自选英雄领取状态
            , choose_first_gift_status = 0
            %% 保存首充赠送重置后的充值列表[{PackageId, N} | ...]
            , reset_charge_list = []
            %% 2020.3.19后充值信息，用于个推仓检礼包（[{time, charge_id, money} | _]）
            , warehouse_charge_list = []
           }
       ).

%% 充值配置数据
-record(charge_data, {
    id = 0          :: non_neg_integer()    %% ID
    ,name = <<>>    :: bitstring()          %% 名称
    ,val = 0        :: float()              %% 金额
    ,gold = 0       :: non_neg_integer()    %% 获得钻石
    ,first_add = 0  :: non_neg_integer()    %% 首次充值获得钻石
    ,add = 0        :: non_neg_integer()    %% 赠送钻石
    ,vip_exp = 0    :: non_neg_integer()
    ,pic = 0        :: non_neg_integer()    %% 图标
    ,is_show = 0    :: 0..1                 %% 是否在充值界面显示
    ,is_iosverify = 1:: 0..1                %% IOS提审服显示
    ,type = 0       :: non_neg_integer()
    ,items = []     :: list()
}).

%% 三倍返利配置数据
-record(triple_rebate_data, {
    id = 0                :: non_neg_integer()    %% ID
    ,charge_sum = 0       :: bitstring()          %% 累计元宝数
    ,reward_times = 0     :: non_neg_integer()    %% 奖励倍数
    ,mail_title = <<>>    :: bitstring()          %% 邮件标题
    ,mail_content = <<>>  :: bitstring()          %% 邮件内容
}).
