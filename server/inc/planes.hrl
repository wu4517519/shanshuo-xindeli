%%----------------------------------------------------
%% 位面改版
%% @author linguohui
%%----------------------------------------------------

-include("attr.hrl").

-define(M_PLANES_VER, 2).    %% 角色位面信息版本号
-define(PLANES_FLOOR_VER, 1).    %% 层数信息版本号
-define(PLANES_TILE_VER, 1).     %% 格子数据信息版本号
-define(PLANES_LOAD_PARTNER_VEER, 1).     %% 租借英雄信息版本号

%%相邻两行显示战斗事件
-define(planes_show_combat_line, 2).     %% 比玩家多两行的战斗事件都要初始化

%% 事件操作方式 
-define(planes_action_lookup, 0).   %% 查看
-define(planes_action_do, 1).       %% 常规确认操作

%% 层数难度
-define(planes_difficulty_normal, 1).   %% 普通
-define(planes_difficulty_difficult, 2). %% 困难

-define(planes_open_lev, planes_data:get_const(planes_open_lev)). %%开放等级
-define(planes_start_unixtime, planes_data:get_const(planes_start_unixtime)). %%起始时间戳
-define(planes_update_day, planes_data:get_const(planes_update_day)).         %%刷新天数
-define(planes_calculating_coefficient, planes_data:get_const(planes_calculating_coefficient)). %%玩家匹配战力取值系数1
-define(planes_filter_condition, planes_data:get_const(planes_filter_condition)).         %%英雄筛选条件{等级，星级，突破等级}
-define(planes_upper_limit_lev, planes_data:get_const(planes_upper_limit_lev)). %%守卫匹配等级上限
-define(planes_lower_limit_lev, planes_data:get_const(planes_lower_limit_lev)). %%守卫匹配等级下限
-define(planes_buff_partner_num, planes_data:get_const(planes_buff_partner_num)). %%玩家英雄背包战力前x名
-define(planes_buff_coefficient, planes_data:get_const(planes_buff_coefficient)). %%有效英雄修正因子
-define(planes_first_map_max_power, planes_data:get_const(planes_first_map_max_power)). %%使用第一次地图最大战力
-define(planes_max_floor, planes_data:get_const(planes_max_floor)). %%最大层数
-define(planes_difficult_limit_lev, planes_data:get_const(planes_difficult_limit_lev)). %%试炼塔n层开启解锁
-define(planes_difficult_max_power, planes_data:get_const(planes_difficult_max_power)). %%难度选择最低战力
-define(planes_minimum_effectiveness, planes_data:get_const(planes_minimum_effectiveness)). %%玩家匹配战力取值系数2
-define(planes_skip_battle_lev, planes_data:get_const(planes_skip_battle_lev)). %%玩家到达80级开启跳过战斗
-define(planes_forever_rock_itemid, planes_data:get_const(planes_forever_rock_itemid)). %%永恒晶石id
-define(planes_minimum_num, planes_data:get_const(planes_minimum_num)). %%保底机器人抽取最低数量
-define(planes_min_combat, planes_data:get_const(planes_min_combat)). %%雇佣英雄平均匹配战力下限
-define(planes_lev_battle_min, planes_data:get_const(planes_lev_battle_min)). %%守卫匹配玩家等级最小区间
-define(planes_lev_battle_max, planes_data:get_const(planes_lev_battle_max)). %%守卫匹配玩家等级最大区间
-define(planes_spar_atk_radio, planes_data:get_const(planes_spar_atk_radio)). %%晶石加成比例(千分比)
-define(formation_role_13_start_num, planes_data:get_const(formation_role_13_start_num)). %%13星上报数量

-define(planes_event_blank, 0).                              %%空事件
-define(planes_event_monster, 1).                            %%怪物
-define(planes_event_guard, 2).                              %%守卫
-define(planes_event_collective_reply, 3).                   %%英雄恢复 （回复泉水）
-define(planes_event_collective_reply2, 4).                  %%英雄恢复 （复活十字架）
-define(planes_event_loan_partner, 5).                       %%英雄租借
-define(planes_event_select_buff, 6).                        %%遗物
-define(planes_event_businessman, 7).                        %%商人


%%28600操作格子协议 参数类型
-define(planes_proto28600_1, 1).                            %%战斗事件阵法
-define(planes_proto28600_2, 2).                            %%战斗事件神器
-define(planes_proto28600_3, 3).                            %%战斗事件自己的英雄
-define(planes_proto28600_4, 4).                            %%战斗事件租借的英雄
-define(planes_proto28600_5, 5).                            %%可选buff事件buffId
-define(planes_proto28600_6, 6).                            %%商人事件点击前往
-define(planes_proto28600_7, 7).                            %%商人事件购买物品
-define(planes_proto28600_8, 8).                            %%商人事件点击离开
-define(planes_proto28600_9, 9).                            %%租借英雄选择id



%%28614操作返回事件类型
-define(planes_proto28614_1, 1).                            %%可选buff事件buff



-define(planes_combat_partner_own, 0).                      %%战斗事件用自己的英雄
-define(planes_combat_partner_loan, 1).                     %%战斗事件用租借的英雄

-define(planes_reward_item, 1).                             %%奖励类型 物品
-define(planes_reward_drop, 2).                             %%奖励类型 掉落


%% 角色位面探宝信息
-record(m_planes, {
    %% 版本号
    ver = ?M_PLANES_VER             ::pos_integer()
    %%当前所在层数 0表示没有进入过地图
    ,floor = 0                      ::pos_integer()
    %% 层数列表信息 #planes_floor{}
    ,floor_list = []                    ::list()
    %%上一次刷新的时间
    ,update_time = 0                    ::pos_integer()
    %%英雄血量列表 {id, radio}
    ,partners_hp_radio = []             ::list()
    %%buff id
    ,buffs = []                         ::list()
    %% buff的额外参数 针对眼泪和战斗胜利事件{id, time}
    ,buffs_ext = []                     ::list()
    %%第一对话已触发的id
    ,session_ids = []                   ::list()
    %%租借的英雄 #planes_load_partner{}
    ,load_partners = []                 ::list()
    %%租借的英雄下一次唯一id
    ,load_partners_next_id = 1          ::pos_integer()
    %%进入副本时的战力
    ,dun_power = 0                      ::pos_integer()
    %%保存阵容{阵容类型，[{位置，id, 是否是租借：0自己英雄 1租借英雄}],神器id}
    ,formation = {1, [], 0}             ::tuple()
    %%历史上是否通关过一次
    ,is_pass = ?false                   ::boolean()
    %%本轮已获得奖励{id, num}
    ,reward_list = []                   ::list()
    %%是否有晶石加成
    ,is_spar = ?false                   ::pos_integer()
}).

%%层数信息
-record(planes_floor, {
    %%版本号
    ver = ?PLANES_FLOOR_VER             ::pos_integer()
    %%层数
    ,floor = 1                          ::pos_integer()
    %%难度
    ,difficulty = ?planes_difficulty_normal ::pos_integer()
    %%地图id
    ,map_id                             ::pos_integer()
    %%当前所在行数
    ,line = 1                           ::pos_integer()
    %%当前所在格子编号
    ,index = 0                          ::pos_integer()
    %%格子信息#planes_tile{}
    ,tile_list = []                     ::list()
    %%是否领取了通关奖励
    ,is_reward = ?false                 ::boolean()
    %%是否可领取通关奖励
    ,is_can_reward = ?false             ::boolean()
    %%是否有宝箱
    ,is_treasure = ?false               ::boolean()
    %%已经匹配了战斗事件的玩家id
    ,fight_ids = []                     ::list()
}).

%% 格子数据信息
-record(planes_tile, {
    %% 版本号
    ver = ?PLANES_TILE_VER              ::pos_integer()
    %%格子索引值{行数, 格子编号}
    ,label = {1, 1}                     ::tuple()
    %% 绑定事件ID 0:表示该格式目前没有事件
    ,evt_id = 0                          ::pos_integer()
    %% 附加数据 用来根据不同事件缓存不同数据信息
    ,ext = []                           ::list()
    %% 怪物血量比例 仅战斗事件使用
    ,defend_radio = []                  ::list()
    %%是否隐藏
    ,is_hide = ?false                   ::boolean()
    %%是否走过
    ,is_walk = ?false                   ::boolean()
    %%商人事件是否选中
    ,is_business = ?false               ::boolean()
    %%战斗事件战力
    ,combat_power = 0                  ::pos_integer()
}).

%% 事件表格数据
-record(planes_evt_data, {
    %%事件Id
    id = 0                              ::pos_integer()
    %%事件类型
    ,type = ?planes_event_blank     ::pos_integer()
    %%额外参数
    ,ext = []                           ::list()
    %%奖励列表
    ,reward_list = []                   ::list()
    %%消失后转换事件id
    ,exchange_id = 0                    ::pos_integer()
    %%组别id 处理多选一
    ,group_id = 0                       ::pos_integer()
}).


%% 租借英雄信息
-record(planes_load_partner, {
    %%版本号
    ver = ?PLANES_LOAD_PARTNER_VEER  ::pos_integer()
    %%位置
    ,pos = 1                             ::pos_integer()
    %%伙伴bid
    ,bid = 1                            ::pos_integer()
    %%等级
    ,lev = 1                            ::pos_integer()
    %%名字
    ,name = <<>>                        ::binary()
    %%星级
    ,star = 1                           ::pos_integer()
    %%突破技能 客户端展示
    ,break_skills = []                  ::list()
    %% 技能
    ,set_skills = []                    ::list()
    %% 技能
    ,skills = []                        ::list()
    %%进阶次数
    ,break_lev = 1                      ::pos_integer()
    %%伙伴战力
    ,power = 1                          ::pos_integer()
    %%使用的皮肤
    ,use_skin = 0                       ::pos_integer()
    %%限时英雄过期时间
    ,end_time = 1                       ::pos_integer()
    %%总属性
    ,all_attr = #attr{}                 :: #attr{}
    %%基础属性
    ,base_attr =  #attr{}               :: #attr{}
    %%伙伴装备
    ,eqms = []                          ::list()
    %%神器
    ,artifacts = []                     ::list()
    %%神装
    ,holy_eqm = []                      ::list()
    %%天赋技能
    ,dower_skill = []                   ::list()
    %%额外参数
    ,ext = []                           ::list()
}).