%%----------------------------------------------------
%% 战力成长日志
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(log_group_power).
-export([
    login/1
    ,logout/1
]).
-include("common.hrl").
-include("role.hrl").
-include("var.hrl").
-include("partner.hrl").
-include("sprite.hrl").
-include("item.hrl").
-include("assets.hrl").
-include("halidom.hrl").
-include("hallows.hrl").
-include("guild_skill.hrl").
-include("guild.hrl").
-include("holiday_arena_team.hrl").
-include("holiday.hrl").
-include("holiday_practise_tower.hrl").

-define(log_group_power_partner_star1, 1).    %% 5-10星伙伴日志
-define(log_group_power_partner_star2, 2).    %% 11星伙伴日志
-define(log_group_power_partner_star3, 3).    %% 12星伙伴日志
-define(log_group_power_partner_star4, 4).    %% 13星伙伴日志
-define(log_group_power_holy_eqm, 5).         %% 神装日志
-define(log_group_power_sprite_tree, 6).      %% 古树日志
-define(log_group_power_sprite, 7).           %% 精灵日志
-define(log_group_power_partner_eqm, 8).      %% 装备日志
-define(log_group_power_halidom, 9).          %% 圣物日志
-define(log_group_power_partner_artifact, 10).%% 符文日志
-define(log_group_power_hallows_lev, 11).     %% 神器等级日志
-define(log_group_power_guild_skill, 12).     %% 工会技能
-define(log_group_power_assets_gold, 13).     %% 钻石
-define(log_group_power_assets_coin, 14).     %% 金币
-define(log_group_power_item_recruit_high, 15).%% 先知水晶
-define(log_group_power_item_recruit, 16).    %% 高级召唤券
-define(log_group_power_assets_guild, 17).     %% 帮贡
-define(log_group_power_holiday_arena_team_lev, 18).     %% 活动组队竞技场段位
-define(log_group_power_assets_guild_break_skill, 19).     %% 公会突破技能
-define(log_group_power_holiday_practise_tower, 20).     %% 英灵武神殿

-define(log_group_power_all, [?log_group_power_partner_star1, ?log_group_power_partner_star2, ?log_group_power_partner_star3, ?log_group_power_partner_star4
    ,?log_group_power_holy_eqm, ?log_group_power_sprite_tree, ?log_group_power_sprite, ?log_group_power_partner_eqm, ?log_group_power_halidom, ?log_group_power_partner_artifact
    ,?log_group_power_hallows_lev, ?log_group_power_guild_skill, ?log_group_power_assets_gold, ?log_group_power_assets_coin
    ,?log_group_power_item_recruit_high, ?log_group_power_item_recruit, ?log_group_power_assets_guild, ?log_group_power_assets_guild_break_skill]).           %% 所有需要上报的日志（登录时上报）

-define(log_group_power_login_out, [?log_group_power_holiday_arena_team_lev, ?log_group_power_holiday_practise_tower]).  %% 登出时上报的

login(Role) ->
    WorldLevStr = util:fbin("~w", [world_lev:get_world_lev()]),
    NRole = save_log(Role, WorldLevStr, ?log_group_power_all),
    {ok, NRole}.
logout(Role) ->
    WorldLevStr = util:fbin("~w", [world_lev:get_world_lev()]),
    NRole = save_log(Role, WorldLevStr, ?log_group_power_login_out),
    {ok, NRole}.

save_log(Role, _WorldLev, []) -> Role;
% 5-10星伙伴需要50级以上上报
save_log(Role = #role{lev = Lev}, WorldLev, [?log_group_power_partner_star1 | Other]) when Lev >= 50 ->
    case var:get_var(Role, day, ?var_day_log_group_power_partner_star1, ?false) of
        ?false ->
            [save_partner_star_log(Role, Star, WorldLev) || Star <- [5, 9, 10]],
            NRole = var:set_var(Role, day, ?var_day_log_group_power_partner_star1, ?true),
            save_log(NRole, WorldLev, Other);
        _ ->
            save_log(Role, WorldLev, Other)
    end;
% 11星伙伴上报
save_log(Role = #role{lev = Lev}, WorldLev, [?log_group_power_partner_star2 | Other]) when Lev >= 50 ->
    case var:get_var(Role, day, ?var_day_log_group_power_partner_star2, ?false) of
        ?false ->
            case partner:check_star_limit(Role, 11) of
                true ->
                    save_partner_star_log(Role, 11, WorldLev),
                    NRole = var:set_var(Role, day, ?var_day_log_group_power_partner_star2, ?true),
                    save_log(NRole, WorldLev, Other);
                _ ->
                    save_log(Role, WorldLev, Other)
            end;
        _ ->
            save_log(Role, WorldLev, Other)
    end;
% 12星伙伴上报
save_log(Role = #role{lev = Lev}, WorldLev, [?log_group_power_partner_star3 | Other]) when Lev >= 50 ->
    case var:get_var(Role, day, ?var_day_log_group_power_partner_star3, ?false) of
        ?false ->
            case partner:check_star_limit(Role, 12) of
                true ->
                    save_partner_star_log(Role, 12, WorldLev),
                    NRole = var:set_var(Role, day, ?var_day_log_group_power_partner_star3, ?true),
                    save_log(NRole, WorldLev, Other);
                _ ->
                    save_log(Role, WorldLev, Other)
            end;
        _ ->
            save_log(Role, WorldLev, Other)
    end;
% 13星伙伴上报
save_log(Role = #role{lev = Lev}, WorldLev, [?log_group_power_partner_star4 | Other]) when Lev >= 50 ->
    case var:get_var(Role, day, ?var_day_log_group_power_partner_star4, ?false) of
        ?false ->
            case partner:check_star_limit(Role, 13) of
                true ->
                    save_partner_star_log(Role, 13, WorldLev),
                    NRole = var:set_var(Role, day, ?var_day_log_group_power_partner_star4, ?true),
                    save_log(NRole, WorldLev, Other);
                _ ->
                    save_log(Role, WorldLev, Other)
            end;
        _ ->
            save_log(Role, WorldLev, Other)
    end;
% 神装日志
save_log(Role = #role{lev = Lev}, WorldLev, [?log_group_power_holy_eqm | Other]) when Lev >= 50 ->
    case var:get_var(Role, day, ?var_day_log_group_power_holy_eqm, ?false) of
        ?false ->
            case check_holy_open(Role) of
                true ->
                    LogData = calc_holy_eqm_log(Role),
                    [do_save_log(Role, util:fbin("~w星神装", [Star]), list_util:keyfind(Star, LogData, 0), WorldLev) || Star <- lists:seq(3, 5)],
                    NRole = var:set_var(Role, day, ?var_day_log_group_power_holy_eqm, ?true),
                    save_log(NRole, WorldLev, Other);
                _ ->
                    save_log(Role, WorldLev, Other)
            end;
        _ ->
            save_log(Role, WorldLev, Other)
    end;
% 古树等级需要80级以上上报
save_log(Role = #role{lev = Lev, m_sprite_tree = #m_sprite_tree{lev = TreeLev}}, WorldLev, [?log_group_power_sprite_tree | Other]) when Lev >= 80 ->
    case var:get_var(Role, day, ?var_day_log_group_power_sprite_tree, ?false) of
        ?false ->
            Type = ?LS("古树等级"),
            log:save(role_power_info, {Role, Type, TreeLev, WorldLev}),
            NRole = var:set_var(Role, day, ?var_day_log_group_power_sprite_tree, ?true),
            save_log(NRole, WorldLev, Other);
        _ ->
            save_log(Role, WorldLev, Other)
    end;
% 精灵日志需要80级以上上报
save_log(Role = #role{lev = Lev}, WorldLev, [?log_group_power_sprite | Other]) when Lev >= 80 ->
    case var:get_var(Role, day, ?var_day_log_group_power_sprite, ?false) of
        ?false ->
            LogData = calc_sprite_log(Role),
            [do_save_log(Role, util:fbin("~w星橙色精灵", [Star]), list_util:keyfind(Star, LogData, 0), WorldLev) || Star <- lists:seq(1, 5)],
            NRole = var:set_var(Role, day, ?var_day_log_group_power_sprite, ?true),
            save_log(NRole, WorldLev, Other);
        _ ->
            save_log(Role, WorldLev, Other)
    end;
% 装备日志
save_log(Role = #role{lev = Lev}, WorldLev, [?log_group_power_partner_eqm | Other]) when Lev >= 50 ->
    case var:get_var(Role, day, ?var_day_log_group_power_partner_eqm, ?false) of
        ?false ->
            LogData = calc_eqm_log(Role),
            [do_save_log(Role, util:fbin("~w星红装", [Star]), list_util:keyfind(Star, LogData, 0), WorldLev) || Star <- lists:seq(4, 6)],
            NRole = var:set_var(Role, day, ?var_day_log_group_power_partner_eqm, ?true),
            save_log(NRole, WorldLev, Other);
        _ ->
            save_log(Role, WorldLev, Other)
    end;

% 圣物日志
save_log(Role = #role{m_halidom = #m_halidom{list = List}, lev = Lev}, WorldLev, [?log_group_power_halidom | Other]) when Lev >= 90 ->
    case var:get_var(Role, day, ?var_day_log_group_power_halidom, ?false) of
        ?false ->
            LogData = [{Id, HalidomLev} || #halidom{id = Id, lev = HalidomLev} <- List],
            [do_save_log(Role, get_halodom_name(Id), list_util:keyfind(Id, LogData, 0), WorldLev) || Id <- lists:seq(1, 5)],
            NRole = var:set_var(Role, day, ?var_day_log_group_power_halidom, ?true),
            save_log(NRole, WorldLev, Other);
        _ ->
            save_log(Role, WorldLev, Other)
    end;

% 符文日志
save_log(Role = #role{lev = Lev}, WorldLev, [?log_group_power_partner_artifact | Other]) when Lev >= 50 ->
    case var:get_var(Role, day, ?var_day_log_group_power_partner_artifact, ?false) of
        ?false ->
            Num = calc_partner_artifact_num(Role),
            Type = ?LS("闪烁符文养成"),
            do_save_log(Role, Type, Num, WorldLev),
            NRole = var:set_var(Role, day, ?var_day_log_group_power_partner_artifact, ?true),
            save_log(NRole, WorldLev, Other);
        _ ->
            save_log(Role, WorldLev, Other)
    end;

% 神器等级日志
save_log(Role = #role{m_hallows = #m_hallows{hallows_list = List}, lev = Lev}, WorldLev, [?log_group_power_hallows_lev | Other]) when Lev >= 50 ->
    case var:get_var(Role, day, ?var_day_log_group_power_hallows_lev, ?false) of
        ?false ->
            HallowsLev = util:if_true(length(List) < 5, 0, util:round((lists:sum([Step || #hallows{step = Step} <- List]) / 5) * 100) / 100),
            Type1 = ?LS("神器平均等级"),
            do_save_log(Role, Type1, HallowsLev, WorldLev),

            RefineLev = util:if_true(length(List) < 5, 0, util:round((lists:sum([RefineLevT || #hallows{refine_lev = RefineLevT} <- List]) / 5) * 100) / 100),
            Type2 = ?LS("神器精炼平均等级"),
            do_save_log(Role, Type2, RefineLev, WorldLev),

            NRole = var:set_var(Role, day, ?var_day_log_group_power_hallows_lev, ?true),
            save_log(NRole, WorldLev, Other);
        _ ->
            save_log(Role, WorldLev, Other)
    end;

% 公会技能平均等级
save_log(Role = #role{guild_bag = #guild_bag{id = Gid}, m_guild_skill = #m_guild_skill{groups = List}, lev = Lev}, WorldLev, [?log_group_power_guild_skill | Other]) when Lev >= 50 ->
    case var:get_var(Role, day, ?var_day_log_group_power_guild_skill, ?false) of
        ?false ->
            HallowsLev = util:if_true(length(List) < 4 orelse Gid == {0, <<>>}, 0, util:round((lists:sum([length(Groupids) + 1 || #guild_skill_group{group_ids = Groupids} <- List]) / 4) * 100) / 100),
            Type1 = ?LS("公会技能平均等级"),
            do_save_log(Role, Type1, HallowsLev, WorldLev),

            NRole = var:set_var(Role, day, ?var_day_log_group_power_guild_skill, ?true),
            save_log(NRole, WorldLev, Other);
        _ ->
            save_log(Role, WorldLev, Other)
    end;

% 钻石余量
save_log(Role = #role{assets = #assets{gold = Gold}, lev = Lev}, WorldLev, [?log_group_power_assets_gold | Other]) when Lev >= 50 ->
    case var:get_var(Role, day, ?var_day_log_group_power_assets_gold, ?false) of
        ?false ->
            Type1 = ?LS("钻石余量"),
            do_save_log(Role, Type1, Gold, WorldLev),
            NRole = var:set_var(Role, day, ?var_day_log_group_power_assets_gold, ?true),
            save_log(NRole, WorldLev, Other);
        _ ->
            save_log(Role, WorldLev, Other)
    end;

% 帮贡余量
save_log(Role = #role{assets = #assets{guild = Guild}, lev = Lev}, WorldLev, [?log_group_power_assets_guild | Other]) when Lev >= 50 ->
    case var:get_var(Role, day, ?var_day_log_group_power_assets_guild, ?false) of
        ?false ->
            Type1 = ?LS("公会贡献余量"),
            do_save_log(Role, Type1, Guild, WorldLev),
            NRole = var:set_var(Role, day, ?var_day_log_group_power_assets_guild, ?true),
            save_log(NRole, WorldLev, Other);
        _ ->
            save_log(Role, WorldLev, Other)
    end;

% 金币
save_log(Role = #role{assets = #assets{coin = Coin}, lev = Lev}, WorldLev, [?log_group_power_assets_coin | Other]) when Lev >= 50 ->
    case var:get_var(Role, day, ?var_day_log_group_power_assets_coin, ?false) of
        ?false ->
            Type1 = ?LS("金币余量"),
            do_save_log(Role, Type1, Coin, WorldLev),
            NRole = var:set_var(Role, day, ?var_day_log_group_power_assets_coin, ?true),
            save_log(NRole, WorldLev, Other);
        _ ->
            save_log(Role, WorldLev, Other)
    end;

% 先知水晶余量
save_log(Role = #role{p_bag = Package, lev = Lev}, WorldLev, [?log_group_power_item_recruit_high | Other]) when Lev >= 50 ->
    case var:get_var(Role, day, ?var_day_log_group_power_item_recruit_high, ?false) of
        ?false ->
            Type1 = ?LS("先知水晶余量"),
            BaseId = 14001,
            {_, HasCount} = package:count(by_base_id, BaseId, Package),
            do_save_log(Role, Type1, HasCount, WorldLev),
            NRole = var:set_var(Role, day, ?var_day_log_group_power_item_recruit_high, ?true),
            save_log(NRole, WorldLev, Other);
        _ ->
            save_log(Role, WorldLev, Other)
    end;

% 高召余量
save_log(Role = #role{p_bag = Package, lev = Lev}, WorldLev, [?log_group_power_item_recruit | Other]) when Lev >= 50 ->
    case var:get_var(Role, day, ?var_day_log_group_power_item_recruit, ?false) of
        ?false ->
            Type1 = ?LS("高召余量"),
            BaseId = 10403,
            {_, HasCount} = package:count(by_base_id, BaseId, Package),
            do_save_log(Role, Type1, HasCount, WorldLev),
            NRole = var:set_var(Role, day, ?var_day_log_group_power_item_recruit, ?true),
            save_log(NRole, WorldLev, Other);
        _ ->
            save_log(Role, WorldLev, Other)
    end;

% 活动组队竞技场段位
save_log(Role = #role{id = RoleId, lev = Lev}, WorldLev, [?log_group_power_holiday_arena_team_lev | Other]) when Lev >= 55 ->
    case holiday_arena_team_lib:is_open(Role) of
        {true, Period, _EndTime} ->
            case get(holiday_arena_team_login_score) of
                ScoreLev when is_integer(ScoreLev) ->
                    MainId = holiday_arena_team_db:get_main_id(RoleId, Period),
                    case catch cluster_lib:call(MainId, holiday_arena_team_db, get_team_role, [RoleId]) of
                        #holiday_arena_team_role{score_lev = ScoreLevT} when ScoreLevT =/= ScoreLev ->
                            Type1 = ?LS("组队段位"),
                            do_save_log(Role, Type1, ScoreLevT, WorldLev),
                            save_log(Role, WorldLev, Other);
                        _ ->
                            save_log(Role, WorldLev, Other)
                    end;
                _ ->
                    save_log(Role, WorldLev, Other)
            end;
        _ ->
            save_log(Role, WorldLev, Other)
    end;

% 公会突破技能
save_log(Role = #role{m_guild_skill = #m_guild_skill{groups = Groups, break_groups = BreakGroups}}, WorldLev, [?log_group_power_assets_guild_break_skill | Other]) ->
    case var:get_var(Role, day, ?var_day_log_group_power_assets_guild_break_skill, ?false) of
        ?false ->
            save_guild_break_skill(Groups, BreakGroups, WorldLev, Role),
            NRole = var:set_var(Role, day, ?var_day_log_group_power_assets_guild_break_skill, ?true),
            save_log(NRole, WorldLev, Other);
        _ ->
            save_log(Role, WorldLev, Other)
    end;

% 英灵武神殿
save_log(Role = #role{m_holiday_practise_tower = #m_holiday_practise_tower{id = Id, camp_id = CampId}}, WorldLev, [?log_group_power_holiday_practise_tower | Other]) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3053_func_practise_tower, ?hd_93053_func_practise_tower, ?hd_993053_func_practise_tower]) of
        #holiday{camp_id = CampId} ->
            case var:get_var(Role, day, ?var_day_log_group_power_holiday_practise_tower, {?false, 0}) of
                {?false, _} ->
                    Type = ?LS("英灵武神殿层数"),
                    do_save_log(Role, Type, Id, WorldLev),
                    NRole = var:set_var(Role, day, ?var_day_log_group_power_holiday_practise_tower, {?true, Id}),
                    save_log(NRole, WorldLev, Other);
                {?true, OldId} when Id > OldId ->
                    Type = ?LS("英灵武神殿层数"),
                    do_save_log(Role, Type, Id, WorldLev),
                    NRole = var:set_var(Role, day, ?var_day_log_group_power_holiday_practise_tower, {?true, Id}),
                    save_log(NRole, WorldLev, Other);
                _ ->
                    save_log(Role, WorldLev, Other)
            end;
        _ ->
            save_log(Role, WorldLev, Other)
    end;
save_log(Role, WorldLev, [_ | Other]) ->
    save_log(Role, WorldLev, Other).

%% 保存日志
do_save_log(Role, Type, Num, WorldLev) ->
    log:save(role_power_info, {Role, Type, Num, WorldLev}),
    ok.

%% 保存日志
do_save_log(Role, Type, Num, WorldLev, LogInfo) ->
    log:save(role_power_info, {Role, Type, Num, WorldLev, LogInfo}),
    ok.

get_halodom_name(1) -> ?LS("水系圣物");
get_halodom_name(2) -> ?LS("火系圣物");
get_halodom_name(3) -> ?LS("风系圣物");
get_halodom_name(4) -> ?LS("光系圣物");
get_halodom_name(5) -> ?LS("暗系圣物");
get_halodom_name(Id) -> util:fbin("~w系圣物", [Id]).

get_career_type(2) ->
    ?LS("法师");
get_career_type(3) ->
    ?LS("战士");
get_career_type(4) ->
    ?LS("坦克");
get_career_type(5) ->
    ?LS("辅助");
get_career_type(Type) ->
    util:fbin("~w职业", [Type]).

%% 上报伙伴星级日志
save_partner_star_log(Role = #role{partner_bag = #partner_bag{partner_list = PList}}, Star, WorldLev) ->
    Type = util:fbin("~w星英雄", [Star]),
    Schedule = length([StarT || #partner{star = StarT} <- PList, StarT == Star]),
    do_save_log(Role, Type, Schedule, WorldLev),
    ok.

%% 上报装备日志
calc_eqm_log(#role{p_eqm = #package{items = Items}, partner_bag = #partner_bag{partner_list = PList}}) ->
    PartnerItems = lists:flatten([Eqms || #partner{eqm = Eqms} <- PList]),
    AllItems = Items ++ PartnerItems,
    Fun = fun(#item{base_id = ItemBid, quantity = AddNum}, Acc) ->
        case item_data:get_star_jie(ItemBid) of
            {Star, _} when Star >= 4 ->
                case item_data:get(ItemBid) of
                    #item_base{quality = Quality} when Quality >= 5 ->
                        OldNum = list_util:keyfind(Star, Acc, 0),
                        lists:keystore(Star, 1, Acc, {Star, OldNum + max(1, AddNum)});
                    _ ->
                        Acc
                end;
            _ ->
                Acc
        end
    end,
    lists:foldl(Fun, [], AllItems).

%% 计算精灵数据
calc_sprite_log(#role{p_bag = #package{items = Items}, m_sprite_tree = #m_sprite_tree{sprites = Sprites}}) ->
    Fun = fun(Data, Acc) ->
        {ItemBid, Num} = case Data of
            #item{base_id = BidT, quantity = AddNum} -> {BidT, AddNum};
            {_, BidT} -> {BidT, 1}
        end,
        case ItemBid == 0 of
            false ->
                case item_data:get(ItemBid) of
                    #item_base{quality = Quality, eqm_jie = Jie, type = Type} when Type =:= ?item_type_sprite andalso Quality >= 4 ->
                        OldNum = list_util:keyfind(Jie, Acc, 0),
                        lists:keystore(Jie, 1, Acc, {Jie, OldNum + Num});
                    _ -> Acc
                end;
            _ -> Acc
        end
    end,
    lists:foldl(Fun, [], Items ++ Sprites).

%% 计算神装数据
calc_holy_eqm_log(#role{p_eqm = #package{items = Items}, partner_bag = #partner_bag{partner_list = PList}}) ->
    PartnerItems = lists:flatten([HolyEqms || #partner{holy_eqm = HolyEqms} <- PList]),
    AllItems = Items ++ PartnerItems,
    Fun = fun(#item{base_id = ItemBid, quantity = AddNum}, Acc) ->
        case item_data:get_star_jie(ItemBid) of
            {Star, _} when Star >= 3-> %% 3星及以上
                case partner_holy_eqm_data:get_rand_attr_group(ItemBid) of
                    {2, _} -> %% 极品神装
                        OldNum = list_util:keyfind(Star, Acc, 0),
                        lists:keystore(Star, 1, Acc, {Star, OldNum + max(1, AddNum)});
                    _ ->
                        Acc
                end;
            _ ->
                Acc
        end
    end,
    lists:foldl(Fun, [], AllItems).

%% 计算符文数量
calc_partner_artifact_num(#role{p_bag = #package{items = Items}, partner_bag = #partner_bag{partner_list = PList}}) ->
    BaseId = 10455,
    Num1 = lists:sum(lists:flatten([[max(1, AddNum) || {_, I = #item{base_id = Bid, quantity = AddNum}} <- Artifacts, Bid == BaseId] || #partner{artifacts = Artifacts} <- PList])),
    Num2 = lists:sum([max(1, AddNum) || I = #item{base_id = Bid, quantity = AddNum} <- Items, Bid == BaseId]),
    Num1 + Num2.

%% 判断神装是否已开启
check_holy_open(#role{lev = RLev}) ->
    WorldLev = world_lev:get_world_lev(),
    (RLev >= partner_holy_eqm_data:get_const(open_lev_condition) andalso WorldLev >= partner_holy_eqm_data:get_const(open_worldlev_condition))
        orelse RLev >= partner_holy_eqm_data:get_const(open_lev_second_condition).

%%上报公会突破日志
save_guild_break_skill([], _BreakGroups, _WorldLev, _Role) ->
    ok;
save_guild_break_skill([#guild_skill_group{career = Type, group_ids = GroupIds} | Rest], BreakGroups, WorldLev, Role) ->
    Return =
        case length(GroupIds) >= 40 of
            true ->
                case lists:keyfind(Type, #guild_skill_break_group.career, BreakGroups) of
                    #guild_skill_break_group{attr_formation = AttrFormation, skill_formation = {_, SkillLev}} ->
                         Fun = fun({AttrId, AttrLev}, AccList) ->
                             NewNumber =
                             case guild_skill_data:get_attr_num(AttrId) of
                                 Number when is_integer(Number) ->
                                     Number;
                                 _ ->
                                     6
                             end,
                            [{NewNumber, AttrLev} | AccList]
                             end,
                        NewAttrFormation = lists:foldl(Fun, [], AttrFormation),
                        NewAttrFormation1 = NewAttrFormation ++ [{5, SkillLev}],
                        NewAttrFormation2 = lists:keysort(1, NewAttrFormation1),
                        LogNum = lists:sum([LogLev || {_, LogLev} <- AttrFormation]),
                        {ok, NewAttrFormation2, LogNum};
                    _ ->
                        {ok, [{1, 0}, {2, 0}, {3, 0}, {4, 0}, {5, 0}], 0}
                end;
            _ ->
                case lists:keyfind(Type, #guild_skill_break_group.career, BreakGroups) of
                    #guild_skill_break_group{attr_formation = AttrFormation, skill_formation = {_, SkillLev}} ->
                        Fun = fun({AttrId, AttrLev}, AccList) ->
                            NewNumber =
                                case guild_skill_data:get_attr_num(AttrId) of
                                    Number when is_integer(Number) ->
                                        Number;
                                    _ ->
                                        6
                                end,
                            [{NewNumber, AttrLev} | AccList]
                              end,
                        NewAttrFormation = lists:foldl(Fun, [], AttrFormation),
                        NewAttrFormation1 = NewAttrFormation ++ [{5, SkillLev}],
                        NewAttrFormation2 = lists:keysort(1, NewAttrFormation1),
                        LogNum = lists:sum([LogLev || {_, LogLev} <- AttrFormation]),
                        {ok, NewAttrFormation2, LogNum};
                    _ ->
                        false
                end
        end,
    case Return of
        {ok, Info, LogNum1} ->
            TypeName = get_career_type(Type),
            LogType = util:fbin(?LS("~ts职业pvp技能等级"), [TypeName]),
            Fun1 = fun({Id, Lev}, AccMsg) ->
                Msg = util:fbin("~w-~w ",[Id, Lev]),
                <<AccMsg/binary, Msg/binary>>
                  end,
            LogInfo = lists:foldl(Fun1, <<>>, Info),
            log:save(join, {Role, ?LS("公会pvp技能"), util:fbin(?LS("~ts可升级玩家"), [TypeName])}),
            do_save_log(Role, LogType, LogNum1, WorldLev, LogInfo);
        _ ->
            skip
    end,
    save_guild_break_skill(Rest, BreakGroups, WorldLev, Role).