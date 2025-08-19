%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2018, liwl
%%% @doc
%%% 伙伴召唤
%%% @end
%%% Created :  14 May 2018 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------

-define(recruit_ver, 7).                        % 版本号
-define(recruit_award_ver, 1).                  % 版本号

%% 随机过程数据保存
-define(recruit_limit_tab, recruit_limit).
-define(recruit_limit_tab_path, "dets/recruit_limit.dets").

-define(recruit_limit_holiday_tab, recruit_limit_holiday).
-define(recruit_limit_holiday_tab_path, "dets/recruit_limit_holiday.dets").

%% 神装抽奖数据保存
-define(holy_eqm_lottery_tab, holy_eqm_lottery_limit).
-define(holy_eqm_lottery_tab_path, "dets/holy_eqm_lottery_limit.dets").

%% 精灵抽奖数据保存
-define(holiday_sprite_lottery_tab, holiday_sprite_limit_lottery).
-define(holiday_sprite_lottery_tab_path, "dets/holiday_sprite_limit_lottery.dets").

%% 召唤方式
-define(recruit_type_once, 1).                  % 召唤一次
-define(recruit_type_ten, 10).                  % 召唤十次

%% 召唤消耗方式
-define(recruit_cost_type_free, 1).                  % 免费
-define(recruit_cost_type_coin, 2).                  % 金币
-define(recruit_cost_type_gold, 3).                  % 优先红钻、再扣钻石
-define(recruit_cost_type_item, 4).                  % 使用道具
-define(recruit_cost_type_ext_item, 5).              % 使用特殊道具

%% 随机库类型
-define(recruit_rand_type_item, 1).             % 道具
-define(recruit_rand_type_partner, 2).          % 伙伴

%% 抽卡按钮附加信息枚举
-define(recruit_draw_five_must_times, 1).       % 再抽X次（五连抽使用，五连抽算五次）必出SS英雄
-define(recruit_draw_five_dist_endtime, 2).     % 五连抽限时折扣结束时间
-define(recruit_draw_five_dist_count, 3).       % 五连抽限时折扣剩余次数
-define(recruit_draw_free_count, 4).            % 卡池专属免费次数
-define(recruit_draw_free_cd_time, 5).          % 免费次数刷新时间

%% 常量宏
-define(recruit_const_free_times, recruit_data:get_const(common_time)). % 每天单抽的免费次数
-define(recruit_const_coin_times, recruit_data:get_const(common_gold)). % 每天单抽的金币次数
-define(recruit_const_free_cd, recruit_data:get_const(c_interval)).     % 免费单抽CD时间
-define(recruit_const_share_role, recruit_data:get_const(share_role)).  % 首次分享奖励
-define(recruit_const_share_day, recruit_data:get_const(share_day)).    % 每日首次分享奖励
-define(recruit_const_free_group_id, [100, 300]).                       % 免费召唤卡库
-define(recruit_high_const_hero_change4, recruit_high_data:get_const(hero_change4)).  % 4星英雄置换消耗
-define(recruit_high_const_hero_change5, recruit_high_data:get_const(hero_change5)).  % 5星英雄置换消耗
-define(recruit_high_const_hero_change, recruit_high_data:get_const(hero_change)).

-define(recruit_award_status_none, 0).                      % 召唤福利未达成
-define(recruit_award_status_award, 1).                     % 召唤福利可领取
-define(recruit_award_status_finish, 2).                    % 召唤福利已领取

-define(recruit_old_groups, [100, 200, 300]).  %% 旧召唤库，用于记录不打折的老号

-define(holy_eqm_lottery_max_log, 20).  %% 神装抽奖最大日志

%% 角色招募数据结构
-record(m_recruit,
        {
         %% 版本号
         ver = ?recruit_ver
         %% 免费CD结束时间
        , free_cd_end = 0
         %% 召唤池数据列表
        , list = []
         %% 置换数据列表
        , convert_list = []
         %% 当前置换状态
        , convert_state = []
         %% 活动召唤列表
        , holiday_list = []
         %% 神装抽奖数据列表
        , holy_eqm_lottery = []
         %% 神装抽奖日志
        , logs = []
        %% 精灵抽奖列表
        , holiday_sprite_lottery_list = []
        %% 精灵设置的bid
        , lucky_sprites = []
        %% 神装许愿设置的id [{1, []}, {2, []}]
        , lucky_holy_eqm = []
        %% 战力前5神装总评分
        , all_score = 0
}).

%% 召唤福利
-record(m_recruit_award,
        {
         %% 版本号
         ver = ?recruit_award_ver
         %% 完成信息
        ,list = []          %% [{id, count, status}]
}).

%% 召唤池数据
-record(recruit_info,
        {
         %% 召唤编号
         group_id = 0
         %% 随机过程统计信息
         , stats = #{}
         %% 附加信息
         , ext = #{}
}).

%% 活动召唤池数据
-record(holiday_info,
{
        %% 召唤编号
        camp_id = 0
        %% 随机过程统计信息
        , stats = #{}
        %% 附加信息
        , ext = #{}
}).

%% 召唤池随机过程限制信息
-record(recruit_limit,
        {
         %% 键
         key
         %% 限制信息
         , info = #{}
}).
