%%----------------------------------------------------
%% 位面探宝
%% @author whjing2011@gmail.com
%%----------------------------------------------------

-include("attr.hrl").

-define(M_SECRET_DUN_VER, 3).    %% 角色位面探宝信息版本号
-define(SECRET_FLOOR_VER, 2).    %% 层数信息版本号
-define(SECRET_TILE_VER, 1).     %% 格子数据信息版本号
-define(SECRET_DUN_ITEM_VER, 1).     %% 背包格子信息版本号
-define(SECRET_DUN_LOAD_PARTNER_VEER, 1).     %% 租借英雄信息版本号

%%格子是否可行走
-define(secret_tile_block, 0).          %% 不可走
-define(secret_tile_walk, 1).           %% 可走

%% 格子事件状态类型
-define(secret_tile_status_doing, 1).   %% 未完成
-define(secret_tile_status_finish, 2).  %% 已完成
-define(secret_tile_status_blank, 3).   %% 无事件

%% 事件操作方式 
-define(secret_dun_action_lookup, 0).   %% 查看
-define(secret_dun_action_do, 1).       %% 常规确认操作

-define(start_unixtime, secret_dun_data:get_const(start_unixtime)). %%起始时间戳
-define(update_day, secret_dun_data:get_const(update_day)).         %%刷新天数
-define(filter_condition, secret_dun_data:get_const(filter_condition)).         %%英雄筛选条件{等级，星级，突破等级}
-define(calculating_coefficient, secret_dun_data:get_const(calculating_coefficient)). %%玩家匹配战力取值系数1
-define(number_player, secret_dun_data:get_const(number_player)). %%租借英雄匹配玩家数量
-define(correction_factor, secret_dun_data:get_const(correction_factor)). %%租借英雄匹配英雄修正系数
-define(combat_section, secret_dun_data:get_const(combat_section)). %%租借英雄玩家战力匹配区间
-define(skip_battle_lev, secret_dun_data:get_const(skip_battle_lev)). %%玩家到达80级开启跳过战斗
-define(upper_limit_lev, secret_dun_data:get_const(upper_limit_lev)). %%守卫匹配等级上限
-define(lower_limit_lev, secret_dun_data:get_const(lower_limit_lev)). %%守卫匹配等级下限

-define(walk_blank, 0).                 %%地编未使用的区域
-define(walk_can_walk, 11).             %%地编可行走区域

-define(secret_dun_event_blank, 0).                              %%空事件
-define(secret_dun_event_monster, 1).                            %%怪物   (配置怪物)
-define(secret_dun_event_guard, 2).                              %%守卫   （试炼之路匹配玩家）
-define(secret_dun_event_treasure, 3).                           %%宝箱   (增加探索度)
-define(secret_dun_event_born, 4).                               %%出生点  （光看）
-define(secret_dun_event_billboard, 5).                          %%告示牌  （光看）
-define(secret_dun_event_gain, 6).                               %%获取道具
-define(secret_dun_event_collective_reply, 7).                   %%英雄恢复 （复活泉）
-define(secret_dun_event_gateway, 8).                            %%传送门
-define(secret_dun_event_loan_partner, 9).                       %%英雄租借
-define(secret_dun_event_rand_reward, 10).                       %%奖励Npc
-define(secret_dun_event_barrier, 11).                           %%可破坏障碍 线索之门 (用道具消失)
-define(secret_dun_event_switch, 12).                            %%开关
-define(secret_dun_event_platform, 13).                          %%升降台
-define(secret_dun_event_forever_barrier, 14).                   %%不可破坏障碍
-define(secret_dun_event_select_buff, 15).                       %%可选buff列表
-define(secret_dun_event_collective_reply2, 16).                 %%英雄恢复 （复活祭坛）
%%-define(secret_dun_event_key_treasure, 4).                       %%钥匙宝箱 (增加探索度， 要用道具解开)
%%-define(secret_dun_event_businessman, 9).                        %%商人 （买东西）
%%-define(secret_dun_event_question, 11).                          %%唯一答案问答题
%%-define(secret_dun_event_guess, 12).                             %%猜拳

%%猜拳
%%-define(secret_dun_fist, 1).       %%拳头
%%-define(secret_dun_cloth, 2).      %%布
%%-define(secret_dun_scissor, 3).    %%剪刀
%%
%%胜负
%%-define(secret_dun_win, 1).       %%胜利
%%-define(secret_dun_lose, 2).      %%失败
%%-define(secret_dun_deuce, 3).     %%平局

-define(secret_dun_buff_quality_blue, 3).     %%buff品质 蓝色
-define(secret_dun_buff_quality_purple, 3).     %%buff品质 紫色
-define(secret_dun_buff_quality_orange, 3).     %%buff品质 橙色



%%23104操作格子协议 参数类型
%%-define(secret_dun_proto23104_1, 1).                            %%问答题问题id
%%-define(secret_dun_proto23104_2, 2).                            %%问答题选项
%%-define(secret_dun_proto23104_3, 3).                            %%猜拳选项
%%-define(secret_dun_proto23104_4, 4).                            %%奖励npc对话id
-define(secret_dun_proto23104_5, 5).                            %%奖励npc对话选项
-define(secret_dun_proto23104_6, 6).                            %%战斗事件阵法
-define(secret_dun_proto23104_7, 7).                            %%战斗事件神器
-define(secret_dun_proto23104_8, 8).                            %%战斗事件自己的英雄
-define(secret_dun_proto23104_9, 9).                            %%可选buff事件buffId
-define(secret_dun_proto23104_10, 10).                          %%租借英雄选择id
-define(secret_dun_proto23104_11, 11).                          %%战斗事件租借的英雄

%%23108操作返回事件类型
%%-define(secret_dun_proto23108_1, 1).                            %%问答题问题id
%%-define(secret_dun_proto23108_2, 2).                            %%猜拳结果
%%-define(secret_dun_proto23108_3, 3).                            %%猜拳自己的选择
%%-define(secret_dun_proto23108_4, 4).                            %%猜拳系统的选择
-define(secret_dun_proto23108_5, 5).                            %%奖励Npc对话id
-define(secret_dun_proto23108_6, 6).                            %%可破坏障碍所需道具
-define(secret_dun_proto23108_7, 7).                            %%可选buff事件buff
-define(secret_dun_proto23108_8, 8).                            %%广告牌内容id
-define(secret_dun_proto23108_9, 9).                            %%获得道具背包的道具

%%特殊处理的奖励类型
-define(secret_dun_reward_type, 3).

-define(secret_dun_combat_partner_own, 1).                      %%战斗事件用自己的英雄
-define(secret_dun_combat_partner_loan, 2).                     %%战斗事件用租借的英雄

-define(secret_dun_reward_item, 1).                             %%奖励类型 物品
-define(secret_dun_reward_prop, 2).                             %%奖励类型 道具
-define(secret_dun_reward_drop, 3).                             %%奖励类型 掉落


%% 角色位面探宝信息
-record(m_secret_dun, {
    %% 版本号
    ver = ?M_SECRET_DUN_VER             ::pos_integer()
    %%当前选择的副本Id
    ,dun_id = 0                         ::pos_integer()
    %%当前所在层数
    ,dun_floor = 1                      ::pos_integer()
    %%当前进度值
    ,val = 0                            ::pos_integer()
    %%通关最大值
    ,max_val = 0                        ::pos_integer()
    %% 格子列表信息 #secret_floor{}
    ,floor_list = []                    ::list()
    %%已通关副本id
    ,dun_ids = []                       ::list()
    %%已领取过首通奖励的副本id
    ,reward_dun_ids = []                ::list()
    %%上一次刷新的时间
    ,update_time = 0                    ::pos_integer()
    %%英雄血量列表
    ,partners_hp_radio = []             ::list()
    %%道具背包#secret_item{}
    ,bag = []                           ::list()
    %%道具背包下一次物品id
    ,bag_next_id = 1                    ::list()
    %%buff
    ,buffs = []                         ::list()
    %%第一对话已触发的id
    ,session_ids = []                   ::list()
    %%租借的英雄 #load_partner{}
    ,load_partners = []                 ::list()
    %%租借的英雄下一次唯一id
    ,load_partners_next_id = 1          ::pos_integer()
    %%进入副本时的战力
    ,dun_power = 0                      ::pos_integer()
    %%保存阵容
    ,formation = {1, [], 0}             ::tuple()
}).

%%层数信息
-record(secret_floor, {
    %%版本号
    ver = ?SECRET_FLOOR_VER             ::pos_integer()
    %%层数
    ,floor = 1                          ::pos_integer()
    %% 当前所在格子
    ,index = 0                          ::pos_integer()
    %%地图id
    ,map_id                             ::pos_integer()
    %%格子信息#secret_tile{}
    ,tile_list = []                     ::list()
    %%走过的格子索引值
    ,walk_tile = []                     ::list()
    %%已经匹配了战斗事件的玩家id
    ,fight_ids = []                     ::list()
}).

%% 格子数据信息
-record(secret_tile, {
    %% 版本号
    ver = ?SECRET_TILE_VER              ::pos_integer()
    %% 格子索引值
    ,index = 0                          ::pos_integer()
    %% 格子是否是可行走区域
    ,is_walk = ?secret_tile_block       ::pos_integer()
    %% 格子事件状态
    ,status = ?secret_tile_status_blank ::pos_integer()
    %% 绑定事件ID 0:表示该格式目前没有事件
    ,evtid = 0                          ::pos_integer()
    %%成功之后获得奖励的次数
    ,win_reward_time = 0                ::pos_integer()
    %%失败之后获得奖励的次数
    ,false_reward_time = 0              ::pos_integer()
    %% 资源ID
    ,res_id = 0                         ::pos_integer()
    %% 是否是出生点
    ,is_born = 0                        ::pos_integer()
    %% 附加数据 用来根据不同事件缓存不同数据信息
    ,ext = []                           ::list()
    %% 怪物血量比例 仅战斗事件使用
    ,defend_radio = []                  ::list()
    %%升降台状态 只有升降台才可能是?true
    ,platform = ?false                  ::boolean()
    %%开关状态 只有开关才可能是?true
    ,switch = ?false                    ::boolean()
    %%是否隐藏
    ,is_hide = ?false                   ::boolean()
}).

%% 事件表格数据
-record(evt_data, {
    %%事件Id
    id = 0                              ::pos_integer()
    %%事件类型
    ,type = ?secret_dun_event_blank     ::pos_integer()
    %%额外参数
    ,ext = []                           ::list()
    %%成功后是否消失
    ,win_delete = ?true                 ::boolean()
    %%失败后是否消失
    ,false_delete = ?true                ::boolean()
    %%成功奖励次数
    ,win_reward_time = 1                ::pos_integer()
    %%成功奖励列表
    ,win_reward_list = []               ::list()
    %%失败奖励次数
    ,false_reward_time = 1              ::pos_integer()
    %%失败奖励列表
    ,false_reward_list = []             ::list()
    %%消失后转换事件id 初始化必须未-1 不能为0
    ,exchange_id = -1                    ::pos_integer()
    %%组别id 处理多选一
    ,group_id = 0                      ::pos_integer()
}).

%% 背包物品列表
-record(secret_item, {
    %%版本号
    ver = ?SECRET_DUN_ITEM_VER          ::pos_integer()
    %%唯一id
    ,id = 1                             ::pos_integer()
    %%基础Id
    ,base_id = 0                        ::pos_integer()
    %%数量
    ,num = 0                            ::pos_integer()
}).

%% 租借英雄信息
-record(load_partner, {
    %%版本号
    ver = ?SECRET_DUN_LOAD_PARTNER_VEER  ::pos_integer()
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