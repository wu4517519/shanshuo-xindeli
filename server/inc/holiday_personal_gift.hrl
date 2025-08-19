%%----------------------------------------------------
%  个人推送礼包
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------

%% 版本号
-define(M_HOLIDAY_PERSONAL_GIFT_VER, 1).  %% 个人推送礼包版本号

%% 个人评分
-define(personal_star_score, 1).                    %% 英雄星级
-define(personal_eqm_score, 2).                     %% 装备
-define(personal_holy_eqm_score, 3).                %% 神装
-define(personal_aftifact_score, 4).                %% 符文
-define(personal_skill_score, 5).                   %% 天赋技能
-define(personal_hallow_lev_score, 6).              %% 神器等级
-define(personal_hallow_refine_score, 7).           %% 神器精炼
-define(personal_halidom_score, 8).                 %% 圣物
-define(personal_guild_skill_score, 9).             %% 公会技能
-define(personal_score_all, [?personal_star_score, ?personal_eqm_score, ?personal_holy_eqm_score, ?personal_aftifact_score,
                            ?personal_skill_score, ?personal_hallow_lev_score, ?personal_hallow_refine_score, ?personal_halidom_score,
                                ?personal_guild_skill_score]).     %% 评分

%% 状态
-define(holiday_personal_status_not, 1).              % 不可购买
-define(holiday_personal_status_act, 2).              % 可购买
-define(holiday_personal_status_gain, 3).             % 已购买

-define(holiday_personal_gift_pop, 1).             % 弹窗前往标识(Ext中)

%% 个人推送礼包信息
-record(m_holiday_personal_gift, {
    %% 版本号
    ver = ?M_HOLIDAY_PERSONAL_GIFT_VER
    %% 周期
    ,period = 0     :: non_neg_integer()
    %% 开启时间
    ,start_time = 0
    %% 结束时间
    ,end_time = 0
    %% 礼包id
    ,award_id = 0
    %% 已购买次数
    ,count = 0
    %% 限购次数
    ,limit_count = 0
    %% 杂项数据
    ,ext = []
}).
