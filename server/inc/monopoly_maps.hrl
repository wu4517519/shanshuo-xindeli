%%----------------------------------------------------
%% 大富翁数据结构
%% 
%% @author linguohui
%%----------------------------------------------------
-define(MONOPOLY_MAPS, 1)  .              %%大富翁版本号
-define(MONOPOLY_STAGE, 2)  .             %%大富翁阶段版本号

-define(monopoly_dice_id, monopoly_maps_data:get_const(monopoly_dice_id)).   %%骰子id
-define(monopoly_dice_rand, monopoly_maps_data:get_const(monopoly_dice_rand)).   %%骰子点数随机范围
-define(monopoly_type_dice, 1).   %%骰子
-define(monopoly_secret_id, monopoly_maps_data:get_const(monopoly_secret_id)).   %%秘籍id
-define(monopoly_secret_rand, monopoly_maps_data:get_const(monopoly_secret_rand)).   %%秘籍可选择范围
-define(monopoly_type_secret, 2).   %%秘籍

-define(monopoly_event_trap_power, monopoly_maps_data:get_const(monopoly_event_trap_power)).   %%陷阱事件战力区间
-define(monopoly_event_boss_power, monopoly_maps_data:get_const(monopoly_event_boss_power)).   %%boss事件战力区间

-define(monopoly_status_normal, 1).   %%无事件
-define(monopoly_status_event, 2).   %%有事件

%%事件
-define(monopoly_event_normal, 1).       %%普通地面
-define(monopoly_event_trap, 2).         %%啊，是陷阱！
-define(monopoly_event_pumpkin, 3)      .%%南瓜大礼包
-define(monopoly_event_fight, 4).       %%强者的对决
-define(monopoly_event_mystery, 5).     %%神秘事件
-define(monopoly_event_packet, 6).      %%天降红包
-define(monopoly_event_boss, 7).        %%大boss出现了
-define(monopoly_event_go, 8).          %%冲鸭！
-define(monopoly_event_vodka, 9).       %%吨吨吨伏特加
-define(monopoly_event_faith, 10).      %%这就是希望么/策划的祝福
-define(monopoly_event_magic, 11).      %%魔女的药锅/BUG修复指南
-define(monopoly_event_end, 12).        %%终点
-define(monopoly_event_flag, 13).       %%弗拉格
-define(monopoly_event_start, 14).      %%起点

%%猜拳
-define(fist, 1).       %%拳头
-define(cloth, 2).      %%布
-define(scissor, 3).    %%剪刀

%%胜负
-define(monopoly_win, 1).       %%胜利
-define(monopoly_lose, 2).      %%失败
-define(monopoly_deuce, 3).     %%平局

%%奖励类型
-define(reward_item, 1).              %%获得道具
-define(reward_randomBuff_Boss, 2).   %% {属性类型, 参数,权重} 获得打Boss的Buff
-define(reward_DamageDoubleBuff, 3).  %%填写技能Id 获得n倍伤害的Buff（大富翁战斗）
-define(reward_rewardDouble, 4).      %%填写个位数倍数 获得n倍奖励
-define(reward_battleWin, 5).         %%直接战斗胜利
-define(reward_blank, 6).             %% 空白

%%buff类型
-define(monopoly_buff_fight, 1).            %%战斗加成buff
-define(monopoly_buff_win, 2).              %%战斗胜利buff
-define(monopoly_buff_reward, 3).           %%奖励翻倍buff

%%第一次对话
-define(monopoly_maps_first_play, 1).       %%第一次进入玩法
-define(monopoly_maps_first_1, 2).          %%第一次进入第一阶段
-define(monopoly_maps_first_2, 3).          %%第一次进入第二阶段
-define(monopoly_maps_first_3, 4).          %%第一次进入第三阶段
-define(monopoly_maps_first_4, 5).           %%第一次进入第四阶段

%%战斗事件对方类型
-define(monopoly_fight_arena, 1).           %%竞技场对手
-define(monopoly_fight_robot, 2).           %%机器人对手

%%阶段数据结构
-record(stage, {
    %%版本号
    ver = ?MONOPOLY_STAGE                       ::pos_integer()
    %%阶段id 活动开始时会更新
    ,id = 0                                     ::pos_integer()
    %%地图id
    ,map_id = 0                                 ::pos_integer()
    %%当前所在位置id
    ,pos = 1                                    ::pos_integer()
    %%探索度
    ,develop = 0                                ::pos_integer()
    %%事件列表{pos, type}
    ,events = []                                ::list()
    %%状态 普通，触发事件
    ,status = ?monopoly_status_normal           ::pos_integer()
    %%flag记录的步数 没有则为0
    ,flag_num = 0                               ::pos_integer()
    %%buff{BuffType, Num, Args}
    ,buffs = []                                 ::pos_integer()
    %% 战斗信息 {Type, Id, Name}
    ,combat_id = {0, 0, <<>>}                        ::tuple()
}).

%% 大富翁数据结构
-record(m_monopoly_maps, {
    %%版本号
    ver = ?MONOPOLY_MAPS                    ::pos_integer()
     %%当前活动id 活动开始时会更新
    ,camp_id = 0                            ::pos_integer()
    %%当前所在阶段id
    ,id = 0                                 ::pos_integer()
    %%各阶段信息#stage{}
    ,stage_list = []                        ::list()
    }
).

