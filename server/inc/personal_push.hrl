%%----------------------------------------------------
%% 个推仓检礼包
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------

-define(m_personal_push_ver, 1).      %% 版本号

%% RFM类型
-define(assess_type_recency, 1).      %% 最近时间
-define(assess_type_frequency, 2).    %% 15天内次数
-define(assess_type_monetary, 3).     %% 15天内金额

%% 触发额外参数类型
-define(endless_first_win_max_id, 1).     %% 无尽试炼首次通过关卡（领取首通奖励时触发）
-define(dungeon_pass_chapter, 2).     %% 主线剧情通关章节
-define(get_partner_star, 3).     %% 获取的英雄星级
-define(element_type_id, 4).     %% 元素圣殿类型id
-define(element_guard_id, 5).     %% 元素圣殿关卡id
-define(heaven_chapter_pass, 6).     %% 通关的天界副本章节
-define(artifact_item, 7).     %% 符文物品信息
-define(holy_eqm_item, 8).     %% 神装物品信息
-define(gain_flag, 9).     %% #gain{}的flag
-define(not_fire_gain_flag_list, [change, partner_decompose, partner_rollback, partner_star]).     %% 不触发神装、符文礼包的Flag

%% 角色个推仓检礼包信息
-record(m_personal_push, {
    ver = ?m_personal_push_ver
    ,fire_type = []         %% 各类型礼包上次触发时间（[{type_id, timestamp} | _]）
    ,fire_not_buy = []      %% 触发过但未购买的礼包（[{gift_id, fire_timestamp} | _]）
    ,fire_gift = []         %% 当前还在有效期内的已激活礼包列表[#personal_push_gift_data{} | _]

    ,ext = []               %% 杂项
}).


%% 角色个推仓检礼包信息
-record(personal_push_gift_data, {
    gift_id = 0                  %% 礼包id
    ,type_id = 0                 %% 礼包类型id
    ,charge_id = 0               %% 充值id
    ,limit_count = 0             %% 限购次数
    ,money = 0                   %% 原价
    ,costly_num = 0              %% 超值数值
    ,valid_time = 0              %% 有效时间
    ,open_cond = []              %% 开启条件
    ,warehouse_id = []           %% 仓检条件
    ,award = []                  %% 奖励
    ,over_time = 0              %% 过期时间戳
    ,buy_count = 0               %% 已购买次数
    ,trigger_id = 0              %% 触发器id
}).