%%%-------------------------------------------------------------------
%%% @author Administrator
%%% @copyright (C) 2020, <COMPANY>
%%% @doc
%%% 新服演武
%%% @end
%%% Created : 10. 4月 2020 11:39  @author linguohui<576623536@qq.com>
%%%-------------------------------------------------------------------
-define(M_HOLIDAY_PRACTISE_TOWER_VER, 1).                %%版本号
-define(M_HOLIDAY_PRACTISE_TOWER_RANK_VER, 1).           %%排行榜版本号
-define(M_HOLIDAY_PRACTISE_TOWER_RANK_ROLE_VER, 1).      %%排行榜玩家版本号

-define(holiday_practise_tower_log_enter_1, 1).      %%日志上报 进入活动界面
-define(holiday_practise_tower_log_enter_2, 2).      %%日志上报 进入爬塔界面
-define(holiday_practise_tower_log_enter_3, 3).      %%日志上报 每日爬塔

-define(holiday_practise_tower_free_time, holiday_practise_tower_data:get_const(holiday_practise_tower_free_time)).   %%每日免费次数
-define(holiday_practise_tower_buy_time, holiday_practise_tower_data:get_const(holiday_practise_tower_buy_time)).   %%每日可购买次数
-define(holiday_practise_tower_max_buy_time, holiday_practise_tower_data:get_const(holiday_practise_tower_max_buy_time)).   %%每日可购买次数最大值
-define(holiday_practise_tower_reset_time, holiday_practise_tower_data:get_const(holiday_practise_tower_reset_time)).   %%每日重新挑战次数
-define(holiday_practise_tower_buy_loss, holiday_practise_tower_data:get_const(holiday_practise_tower_buy_loss)).   %%购买挑战次数消耗
-define(holiday_practise_tower_max_rank, holiday_practise_tower_data:get_const(holiday_practise_tower_max_rank)).   %%排行榜最大数量

%%英灵武神殿数据结构
-record(m_holiday_practise_tower, {
    %%版本号
    ver = ?M_HOLIDAY_PRACTISE_TOWER_VER     ::pos_integer()
    %% 当前活动id
    ,camp_id = 0                            ::pos_integer()
    %%已通关关卡
    ,id = 0                                 ::pos_integer()
    %%剩余挑战次数
    ,times = 0                              ::pos_integer()
    %%剩余可购买次数
    ,last_buy_times = 0                     ::pos_integer()
    %%剩余可重新挑战的次数
    ,last_anew_times = 0                    ::pos_integer()
    %%上一次更新挑战次数的时间戳
    ,update_unixtime = 0                    ::pos_integer()
    %%boss血量比例
    ,hp_radio = []                          ::list()
    %%是否可以选择重新挑战和上一次Boss血量比例
    ,is_combat = {?false, []}               ::tuple()
    %%当前是否是重新挑战
    ,is_recombat = ?false                   ::list()
    %%保存上一次活动的数据
    ,save_list = []                         ::list()
    %%额外参数
    ,ext = []                               ::list()
}).

%%英灵武神殿排行榜数据结构
-record(practise_role_rank, {
    %%版本号
    ver = ?M_HOLIDAY_PRACTISE_TOWER_RANK_ROLE_VER   ::pos_integer()
    %% 玩家id
    ,id = {0, <<>>}                                 ::tuple()
    %%等级
    ,lev = 0                                        :: pos_integer()
    %%头像id
    ,face_id = 0                                    :: pos_integer()
    %%头像框基础Id
    ,avatar_bid = 0                                  :: pos_integer()
    %%名字
    ,name = <<>>                                     :: string()
    %%关卡数
    ,val = 0                                        ::pos_integer()
    %%更新时间戳
    ,unixtime = 0                                   ::pos_integer()
    %%战力
    ,power = 0                                      ::pos_integer()
    %%排名
    ,rank = 0                                       ::pos_integer()
    %%录像Id
    ,video_id = 0                                   ::pos_integer()
    %%自定义头像时间
    ,face_update_time = 0                           ::pos_integer()
    %%自定义头像时间
    ,face_file = <<>>                               ::string()
    %%额外参数
    ,ext = []                                       ::list()
}).

%%英灵武神殿排行榜数据结构
-record(holiday_practise_tower_rank, {
    %%版本号
    ver = ?M_HOLIDAY_PRACTISE_TOWER_RANK_VER ::pos_integer()
    %%唯一标识 平台和区号
    ,platform_zone = {<<>>, 0}               ::tuple()
    %% 当前活动id
    ,camp_id = 0                             ::pos_integer()
    %%当前排行榜数据#practise_role_rank{}
    ,rank_list = []                          ::list()
    %%上一期排行榜数据#practise_role_rank{}
    ,old_rank_list = []                      ::list()
    %%额外参数
    ,ext = []                                ::list()
}).

