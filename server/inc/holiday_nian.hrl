%%----------------------------------------------------
%% 年兽活动
%% @author holiday_nian.hrl
%%----------------------------------------------------
-define(M_HOLIDAY_NIAN_VER, 2).         %% 角色年兽信息版本号
-define(HOLIDAY_NAIN_MGR_VER, 2).       %% 年兽事件管理器版本号
-define(NIAN_TILE_VER, 1).              %% 年兽格子版本号
-define(NIAN_ITEM_VER, 1).              %% 年兽道具背包版本号
-define(ROLE_MONSTER_RANK_VER, 1).      %% 玩家年兽伤害排行榜信息版本号
-define(HOLIDAY_NIAN_PLAYERS_VER, 1).   %% 年兽交互玩家信息版本号

%%
%%格子是否可行走
-define(holiday_nian_tile_block, 0).     %% 不可走
-define(holiday_nian_tile_walk, 1).      %% 可走


%% 事件操作方式
-define(holiday_nian_action_lookup, 0).   %% 查看
-define(holiday_nian_action_do, 1).       %% 常规确认操作

-define(holiday_nian_update_time, holiday_nian_data:get_const(holiday_nian_update_time)).                               %%一天刷新的时间点
-define(holiday_nian_map_id, holiday_nian_data:get_const(holiday_nian_map_id)).                                         %%地图id
-define(holiday_nian_power_time, holiday_nian_data:get_const(holiday_nian_power_time)).                                 %%记录战力保存时间（小时）
-define(holiday_nian_tribute_id, holiday_nian_data:get_const(holiday_nian_tribute_id)).                                 %%贡品Id
-define(holiday_nian_default_face, holiday_nian_data:get_const(holiday_nian_default_face)).                             %%默认表情
-define(firework_itemid, holiday_nian_data:get_const(firework_itemid)).                                                 %%烟花Id


-define(holiday_nian_red_packet_max_num, holiday_nian_data:get_const(holiday_nian_red_packet_max_num)).                 %%每次刷新全服可领取红包次数
-define(holiday_nian_red_packet_day_limit, holiday_nian_data:get_const(holiday_nian_red_packet_day_limit)).             %%每日玩家可领红包最大数
-define(holiday_nian_red_packet_display_num, holiday_nian_data:get_const(holiday_nian_red_packet_display_num)).         %%红包展示数量

-define(holiday_nian_timer_monster_time, holiday_nian_data:get_const(holiday_nian_timer_monster_time)).                 %%限时年兽保存时间
-define(holiday_nian_timer_monster_free_time, holiday_nian_data:get_const(holiday_nian_timer_monster_free_time)).       %%限时年兽免费挑战次数
-define(holiday_nian_timer_monster_buy_time, holiday_nian_data:get_const(holiday_nian_timer_monster_buy_time)).         %%限时年兽购买挑战次数
-define(holiday_nian_timer_monster_buy_price, holiday_nian_data:get_const(holiday_nian_timer_monster_buy_price)).       %限时%年兽购买挑战次数价格

-define(holiday_nian_gold_nian_appears, holiday_nian_data:get_const(holiday_nian_gold_nian_appears)).                   %%金色年兽召唤条件（年三十 9：00）
-define(holiday_nian_gold_monster_time, holiday_nian_data:get_const(holiday_nian_gold_monster_time)).                   %%金色年兽保存时间(秒)
-define(holiday_nian_gold_monster_free_time, holiday_nian_data:get_const(holiday_nian_gold_monster_free_time)).         %%金色年兽免费挑战次数
-define(holiday_nian_gold_monster_buy_time, holiday_nian_data:get_const(holiday_nian_gold_monster_buy_time)).           %%金色年兽购买挑战次数
-define(holiday_nian_gold_monster_buy_price, holiday_nian_data:get_const(holiday_nian_gold_monster_buy_price)).         %%金色年兽购买挑战次数价格

-define(other_players_time, holiday_nian_data:get_const(other_players_time)).                                           %%交互玩家保存时间（秒）
-define(other_players_limit, holiday_nian_data:get_const(other_players_limit)).                                         %%地图显示多少个其它在线玩家

-define(make_progress_value, holiday_nian_data:get_const(make_progress_value)).                                         %%补进度值（千分比）
-define(make_progress_cd, holiday_nian_data:get_const(make_progress_cd)).                                               %%多久没召唤年兽，可补进度值（小时）
-define(make_progress_check_cd, holiday_nian_data:get_const(make_progress_check_cd)).                                   %%多久补一次进度值（秒）
-define(firework_reward_drop, holiday_nian_data:get_const(firework_reward_drop)).                                       %%烟花奖励掉落ID

-define(holiday_nian_walk_blank, 0).                              %%地编未使用的区域

-define(holiday_nian_dun_event_blank, 0).                         %%空事件
-define(holiday_nian_event_monster, 1).                           %%小怪物
-define(holiday_nian_event_born, 2).                              %%出生点
-define(holiday_nian_event_billboard, 3).                         %%告示牌
-define(holiday_nian_event_gain, 4).                              %%获取道具
-define(holiday_nian_event_npc, 5).                               %%Npc
-define(holiday_nian_event_barrier, 6).                           %%可破坏障碍
-define(holiday_nian_event_forever_barrier, 7).                   %%不可破坏障碍
-define(holiday_nian_event_gain_character, 8).                    %%获得字
-define(holiday_nian_event_gain_tribute, 9).                      %%获得贡品
-define(holiday_nian_event_gain_fireworks, 10).                   %%获得烟花
-define(holiday_nian_event_red_packet, 11).                       %%红包
-define(holiday_nian_event_timer_monster, 12).                    %%限时年兽
-define(holiday_nian_event_gold_monster, 13).                     %%金色年兽
-define(holiday_nian_event_timer_monster_sleep, 14).              %%限时年兽（不可挑战状态）
-define(holiday_nian_event_gold_monster_sleep, 15).               %%金色年兽（不可挑战状态）


%%28203操作格子协议 参数类型
-define(holiday_nian_proto28203_1, 1).                            %%战斗事件阵法
-define(holiday_nian_proto28203_2, 2).                            %%战斗事件神器
-define(holiday_nian_proto28203_3, 3).                            %%战斗事件自己的英雄
-define(holiday_nian_proto28203_4, 4).                            %%是否跳过战斗

%%28205操作返回事件类型
-define(holiday_nian_proto28205_1, 1).                            %%告示牌id
-define(holiday_nian_proto28205_2, 2).                            %%npc对话id
-define(holiday_nian_proto28205_3, 3).                            %%可破坏障碍道具列表
-define(holiday_nian_proto28205_4, 4).                            %%获得道具背包的道具

-define(holiday_nian_reward_item, 1).                             %%奖励类型 物品
-define(holiday_nian_reward_prop, 2).                             %%奖励类型 道具
-define(holiday_nian_reward_drop, 3).                             %%奖励类型 掉落

-define(holiday_nian_update_type_normal, 1).                      %%刷新事件类型 常规刷新
-define(holiday_nian_update_type_special, 2).                     %%刷新事件类型 特殊刷新

-define(holiday_nian_red_packet_gruop_id, 10701).                 %%红包事件组id
-define(holiday_nian_timer_monster_group_id, 19001).              %%限时年兽主事件组id（可挑战和不可挑战状态）
-define(holiday_nian_timer_monster_group_id2, 19002).             %%限时年兽副事件组id（可挑战和不可挑战状态）
-define(holiday_nian_gold_monster_group_id, 19051).               %%金色年兽主事件组id（可挑战和不可挑战状态）
-define(holiday_nian_gold_monster_group_id2, 19052).              %%金色年兽副事件组id（可挑战和不可挑战状态）

%% 角色年兽信息
-record(m_holiday_nian, {
    %% 版本号
    ver = ?M_HOLIDAY_NIAN_VER           ::pos_integer()
    %%活动Id
    ,camp_id = 0                        ::pos_integer()
    %%当前所在格子索引值
    ,now = 0                            ::pos_integer()
    %% 格子列表信息 #nian_tile{}
    ,tile_list = []                     ::list()
    %%常规事件已刷新过的次数
    ,update_time = 0                    ::pos_integer()
    %%红包事件已刷新过的次数
    ,red_packet_update_time = 0         ::pos_integer()
    %%限时年兽事件已刷新过的次数
    ,timer_monster_update_time = 0      ::pos_integer()
    %%地图id
    ,map_id = 0                         ::pos_integer()
    %%道具背包#holiday_nian_item{}
    ,bag = []                           ::list()
    %%道具背包下一次物品id
    ,bag_next_id = 1                    ::list()
    %%保存的战力
    ,power = 0                          ::pos_integer()
    %%记录战力的时间戳
    ,power_unixtime = 0                 ::pos_integer()
    %%限时年兽挑战次数{剩余次数，已购买次数}
    ,timer_monster_combat_time = {0, 0}  ::pos_integer()
    %%金色年兽挑战次数{剩余次数，已购买次数}
    ,gold_monster_combat_time = {0, 0}  ::pos_integer()
    %%集字次数{id, num}
    ,collection = []                    ::list()
    %%旧数据
    ,old_data = []                      ::list()
    %%是否刷新过金色年兽
    ,is_gold = ?false                   ::boolean()
    %%保存的表情{pos, id}
    ,face = []                          ::list()
    %%交互玩家数据 #player{}
    ,player = []                        ::list()
    %%记录交互玩家的时间戳
    ,player_unixtime = 0                ::pos_integer()
}).


 %%格子数据信息
-record(nian_tile, {
    %% 版本号ca
    ver = ?NIAN_TILE_VER                 ::pos_integer()
    %% 格子索引值
    ,index = 0                           ::pos_integer()
    %% 格子是否是可行走区域
    ,is_walk = ?holiday_nian_tile_block  ::pos_integer()
    %% 绑定事件ID 0:表示该格式目前没有事件
    ,evtid = 0                           ::pos_integer()
    %%事件组id
    ,group_id = 0                        ::pos_integer()
    %% 资源ID
    ,res_id = 0                          ::pos_integer()
    %% 是否是出生点
    ,is_born = 0                         ::pos_integer()
    %% 附加数据 用来根据不同事件缓存不同数据信息
    ,ext = []                            ::list()
}).

%%年兽事件管理器
-record(holiday_nian, {
    %% 版本号
    ver = ?HOLIDAY_NAIN_MGR_VER          ::pos_integer()
    %%唯一标识 平台和区号
    ,platform_zone = {<<>>, 0}           ::tuple()
    %%活动id
    ,camp_id = 0                         ::pos_integer()
    %%常规事件已更新的次数
    ,update_time = 0                     ::pos_integer()
    %%当前进度值
    ,val = 0                             ::pos_integer()
    %%当前需要刷新的限时事件组id
    ,timer_event_list = []               ::list()
    %%红包事件已刷新的次数
    ,red_packet_update_time = 0          ::pos_integer()
    %%当前全服可领取剩余红包的个数
    ,last_red_packet_num = 0             ::pos_integer()
    %%当前全服领取红包情况{id, name, face_id, avatar_bid, reward_list, unixtime}
    ,red_packet_information = []         ::list()
    %%限时年兽刷新的次数
    ,timer_monster_time = 0              ::pos_integer()
    %%当前限时年兽过期时间戳
    ,timer_monster_end_unixtime = 0      ::pos_integer()
    %%当前限时年兽排行榜
    ,timer_monster_rank = []             ::pos_integer()
    %%金色年兽过期时间戳（只刷一次）
    ,gold_monster_end_unixtime = 0      ::pos_integer()
    %%金色年兽排行榜（只刷一次）
    ,gold_monster_rank = []             ::pos_integer()
    %%红包比例系数（千分比）
    ,red_packet_radio = 0               ::pos_integer()
}).

%% 事件配置表数据
-record(holiday_nian_evt_data, {
    %%事件Id
    id = 0                                       ::pos_integer()
    %%事件类型
    ,type = ?holiday_nian_dun_event_blank        ::pos_integer()
    %%额外参数
    ,ext = []                                    ::list()
    %%成功奖励列表
    ,win_reward_list = []                        ::list()
    %% 主格子事件id
    ,main_id = 0                                 ::pos_integer()
}).

%% 玩法背包物品数据
-record(holiday_nian_item, {
    %%版本号
    ver = ?NIAN_ITEM_VER                ::pos_integer()
    %%唯一id
    ,id = 1                             ::pos_integer()
    %%基础Id
    ,base_id = 0                        ::pos_integer()
    %%数量
    ,num = 0                            ::pos_integer()
}).

%%玩家年兽伤害排行榜信息
-record(role_monster_rank, {
    %%版本号
    ver = ?ROLE_MONSTER_RANK_VER             :: pos_integer()
    %%玩家id
    ,r_id = {0, <<>>}                        :: tuple()
    %%等级
    ,lev = 0                                 :: pos_integer()
    %%头像id
    ,face_id = 0                             :: pos_integer()
    %%头像框基础Id
    ,avatar_bid = 0                          :: pos_integer()
    %%名字
    ,name = <<>>                             :: string()
    %%总伤害
    ,dps = 0                                 :: pos_integer()
    %%战力
    ,power = 0                               :: pos_integer()
    %%排名
    ,rank = 0                                ::pos_integer()
    %%刷新时间戳
    ,unixtime = 0                            ::pos_integer()
}).

%%年兽交互玩家信息
-record(player, {
    %%版本号
    ver = ?HOLIDAY_NIAN_PLAYERS_VER          :: pos_integer()
    %%玩家id
    ,r_id = {0, <<>>}                        :: tuple()
    %%名字
    ,name = <<>>                             :: string()
    %%头像id
    ,look_id = 0                             :: pos_integer()
    %%总伤害
    ,honor_id = 0                            :: pos_integer()
    %%表情
    ,face = []                               :: list()
}).

