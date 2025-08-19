%%----------------------------------------------------
%% 活动
%% @author whjing2011@gmail.com
%%----------------------------------------------------

-define(activity_status_end,  0).       %% 活动状态关闭
-define(activity_status_start,   1).    %% 活动状态开启

-record(activity, {
        id = 0
        ,status = 0             %% 规定：0-未开启
        ,name = <<>>
        ,data = []              %% 扩展参数
        ,ext_args = []          %% 附加信息
    }
).

%% 全服
-define(activity_holiday_role, 10).                  %% 个人活动
-define(activity_holiday_charge_series, 11).         %% 连充奖励
-define(activity_holiday_mergesrv, 21).              %% 合服活动图标
-define(activity_holiday_all, 0).                   %% 总活动图标（运营活动）
-define(activity_holiday_opensrv, 0).               %% 开服活动图标
-define(activity_escort_double, 17).                 %% 护送双倍活动图标
-define(activity_guild_war, 22).                     %% 联盟战
-define(activity_group_control, 103).                %% 跨服时空
-define(activity_days_rank, 108).                    %% 七天排行
-define(activity_days_cluster_rank, 109).            %% 跨服七天排行
-define(activity_arena_champion, 14).                %% 竞技场
-define(activity_arena_cluster_champion, 16).        %% 跨服冠军赛
-define(activity_zs_war, 18).                        %% 众神战场
-define(activity_guild_dun_double, 20).              %% 联盟副本双倍
-define(activity_sky_ladder, 23).                    %% 跨服天梯
-define(activity_sky_ladder_merge, 24).              %% 天梯争霸
-define(activity_arena_peak_champion, 26).           %% 巅峰冠军赛

-define(activity_role_auth, 110).                    %% 实名认证

-define(activity_holiday_login, 908).                %% 节日登陆活动
-define(activity_holiday_merge_login, 909).          %% 合服登陆活动
-define(activity_holiday_spring_login, 1101).        %% 春节登录
-define(activity_holiday_Valentine_login, 1102).     %% 情人节登录
-define(activity_holiday_charge_gift, 1103).     %% 情人节登录

%% 个人（从501开始）
-define(activity_day_charge, 501).                   %% 每日首充
-define(activity_first_charge_gift, 502).            %% 首充礼包
-define(activity_first_day_goals, 503).              %% 七日目标
-define(activity_first_welfare, 504).                %% 限时招募
-define(activity_login_days, 505).                   %% 七日登录
-define(activity_login_star_gift, 506).              %% 星级限时活动
-define(activity_month_fund,507).                    %% 超值基金
-define(activity_new_login_days, 508).               %% 新七日登录
-define(activity_first_charge_gift2, 512).           %% 首充礼包2
-define(activity_1029_charge_gift, 513).             %% 新服限购礼包
-define(activity_icon_first_charge3, 522).           %% 首充礼包3
-define(activity_icon_first_charge4, 523).           %% 首充礼包4
-define(activity_icon_first_charge5, 524).           %% 首充礼包5
-define(activity_icon_holiday_dime, 530).            %% 战力飞升礼包
-define(activity_icon_holiday_return, 801).           %% 回归活动
-define(activity_icon_holiday_personal, 802).        %% 个人推送礼包
-define(activity_icon_9377_vip, 803).                %% 9377VIP
-define(activity_icon_holiday_personal_fire, 804).   %% 个推触发礼包
-define(activity_icon_monopoly_maps, 805).           %% 圣夜奇境
-define(activity_icon_holiday_return_new, 806).           %% 新版回归活动
-define(activity_icon_holiday_nian, 807).            %% 年兽活动
-define(activity_icon_personal_push, 809).           %% 个推仓检礼包
-define(activity_icon_holiday_arena_team, 812).      %% 活动竞技场
-define(activity_dial, 1002).                        %% 转盘活动
-define(activity_first_day_goals2, 1503).            %% 七日目标2期图标
-define(activity_first_day_goals3, 2503).            %% 七日目标3期图标
-define(activity_first_day_goals4, 3503).            %% 七日目标4期图标
-define(activity_first_day_goals7, 4503).            %% 七日目标7期图标


%% 附加参数类型
-define(activity_ext_name, 1).      %% 图标资源名称
