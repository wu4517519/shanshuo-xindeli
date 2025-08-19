%%% @author 刘锋林
%%% @doc  星宫头文件
%%%
%%% @end
%%%-------------------------------------------------------------------

-define(M_STAR_VER, 1).                               %% 角色星命数据版本号
-define(M_STAR_TOWER_VER, 1).                         %% 角色星命塔数据版本号
-define(M_STAR_DIVINATION_VER, 1).                    %% 角色星命占卜数据版本号
-define(STAR_VER, 1).                                 %% 星命套装数据版本号

%% 常量
-define(star_max_fetter, 2).                           %% 最大羁绊伙伴数
-define(star_max_partner_fetter, 2).                   %% 伙伴最大羁绊数
-define(star_max_break_lev, 5).                        %% 最大突破次数
-define(star_max_lev, 50).                             %% 最大等级
-define(star_divination_type_1, 1).                    %% 占卜类型(砖石占卜)
-define(star_divination_type_2, 2).                    %% 占卜类型(星魂占卜)

-define(star_tower_award_none, 0).                     %% 首通奖励 未达成
-define(star_tower_award_award, 1).                    %% 首通奖励 可领取
-define(star_tower_award_finish, 2).                   %% 首通奖励 已领取

-define(star_day_free_count, star_tower_data:get_constant(free_times)). %% 每日星命塔免费挑战次数


%% 星命套装属性
-record(star, {
    ver = ?STAR_VER             :: non_neg_integer()                        %% 版本号
    ,set_id = 0                 :: non_neg_integer()                        %% 套装id
    ,break_lev = 0              :: non_neg_integer()                        %% 突破次数
    ,lev = 0                    :: non_neg_integer()                        %% 等级
    ,natals = []                :: list()                                   %% 命格
    ,add_attr = []              :: list()                                   %% 属性加成
    ,fetter_attr = []           :: list()                                   %% 羁绊属性加成
    ,set_skill_id = 0           :: non_neg_integer()                        %% 当前套装技能
    ,power = 0                  :: non_neg_integer()                        %% 战力
}).

%% 玩家星命塔数据
-record(m_star_tower, {
    ver = ?M_STAR_TOWER_VER       :: non_neg_integer()                      %% 版本号
    ,max_tower = 0                :: non_neg_integer()                      %% 最大通关层数
    ,award_list = []              :: list()                                 %% 首通奖励
}).

%% 玩家星命占卜数据
-record(m_star_divination, {
    ver = ?M_STAR_DIVINATION_VER        :: non_neg_integer()                      %% 版本号
    ,luck = 1                           :: non_neg_integer()                      %% 当前运势
    ,quality = 1                        :: non_neg_integer()                      %% 当前占卜品质
    ,all_count = 0                      :: non_neg_integer()                      %% 占卜累计总次数
    ,flag = 0                           :: non_neg_integer()                      %% 免费次数是否使用
    ,ref_count = 0                      :: non_neg_integer()                      %% 运势刷新次数
    ,day_gold_count = 0                 :: non_neg_integer()                      %% 今日钻石占卜次数
    ,day_hun_count = 0                  :: non_neg_integer()                      %% 今日星魂占卜次数
}).

%% 录像数据
-record(tower_replay_data, {
    type = 0                      :: non_neg_integer()                      %% 通关记录类型(1:最少时间  2:最低战力)
    ,rid = 0                      :: non_neg_integer()                      %% 玩家id
    ,sid = 0                      :: binary()                               %% 玩家服务器id
    ,name = <<>>                  :: binary()                               %% 名字
    ,face_id = 0                  :: non_neg_integer()                      %% 头像
    ,time = 0                     :: non_neg_integer()                      %% 通关时间
    ,power = 0                    :: non_neg_integer()                      %% 战力
    ,repaly_id = 0                :: non_neg_integer()                      %% 录像
    ,face_update_time = 0 %% 自定义头像更新时间
    ,face_file = <<>>     %% 自定义头像
}).

%% 星命塔录像数据
-record(star_tower_replay, {
    tower = 0                     :: non_neg_integer()                      %% 层数
    ,replays = []                 :: [#tower_replay_data{}]               %% 录像信息
}).

%% 玩家数据
-record(m_star, {
    ver = ?M_STAR_VER             :: non_neg_integer()                      %% 版本号
    ,star_list = []               :: [#star{}]                              %% 开启的星命套装
    ,fetter_list = []             :: list()                                 %% 英雄羁绊数据
    ,all_attr = []                :: list()                                 %% 总属性加成(不包含羁绊属性)(弃用)
}).
