%%----------------------------------------------------
%% 周报
%%
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-define(M_WEEKLY_VER, 1).     %% 周报版本号
-define(ROLE_WEEKLY_REPORT_VER, 1).     %% 周报版本号



%% 角色周报数据(每次登出时同步到dets)
-record(m_weekly, {
    ver = ?M_WEEKLY_VER

    ,used_partners = []         %% 使用的英雄（[{Bid, Times} | ...]）
    ,get_partner = []           %% 获得5星英雄[Bid | ...]
    ,get_gold = 0               %% 获得钻石数量
    ,get_high_recruit = 0       %% 获得高级召唤券数量
    ,get_crystal = 0            %% 获得水晶数量
    ,get_sprite = []            %% 获得精灵[Bid | ...]
    ,send_point = 0             %% 赠送友情点次数


}).

%% dets周报数据
-record(role_weekly_report, {
    ver = ?ROLE_WEEKLY_REPORT_VER
    ,rid = {{0, <<>>}, 0}            %% {角色RoleId,本周日23:59:59}
    ,end_time = 0               %% 本周期结束时间

    ,account = <<>>             %% 帐号
    ,name = <<>>                %% 角色名
    ,lev = 1                    %% 等级
    ,face_id = 0                %% 头像
    ,power = 0                  %% 战力
    ,channel = 0                %% 渠道

    ,have_partners = []         %% 拥有的英雄（[{Id, Bid, Star, PLev, BreakLev, CampType, UseSkin} | ...]）
    ,used_partners = []         %% 使用的英雄（[{Bid, Times} | ...]）
    ,get_partner = []           %% 获得5星英雄[Bid | ...]
    ,get_gold = 0               %% 获得钻石数量
    ,get_high_recruit = 0       %% 获得高级召唤券数量
    ,get_crystal = 0            %% 获得水晶数量
    ,get_sprite = []            %% 获得精灵[Bid | ...]
    ,send_point = 0             %% 赠送友情点次数
    ,login_day = 0              %% 登录天数
    ,acc_time = 0               %% 累计在线时长

    ,arena_elite_lev = 0        %% 超凡段位赛最高段位
    ,arena_cluster_rank = 0     %% 跨服竞技场排名
    ,star_tower_rank = 0        %% 试练塔排名
    ,arena_score = 0            %% 竞技场最高积分
    ,endless_rank = 0           %% 无尽试炼排名
    ,sky_ladder_rank = 0        %% 跨服天梯排名
    ,cluster_champion_rank = 0  %% 周冠军赛排名
    ,arena_team_rank = 0        %% 组队竞技场排名
    ,element_rank = 0           %% 元素圣殿排名
    ,drama_rate = 0             %% 剧情进度排名
    ,tag_list = []              %% 标签库[标签id | ...]

    ,ext = []                   %% 杂项

}).

