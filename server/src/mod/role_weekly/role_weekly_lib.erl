%%----------------------------------------------------
%% 玩家周报数据处理
%%
%%
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(role_weekly_lib).
-export([
    get_weekly_data/1
    ,get_tag_list/3
    ,send_weekly_share_award/1
]).
-export([
    gm_get_weekly_data/1
    ,gm_send_weekly_mail/1
    ,gm_send_all_weekly_mail/0
]).
-include("common.hrl").
-include("role.hrl").
-include("weekly.hrl").
-include("login.hrl").
-include("var.hrl").
-include("combat.hrl").
-include("item.hrl").
-include("rank.hrl").
-include("partner.hrl").
-include("mail.hrl").

%% @doc GM请求当周周报数据
gm_get_weekly_data(RoleId) ->
    case role_weekly_mgr:get_data(RoleId) of
        Data = #role_weekly_report{end_time = EndTime, face_id = FaceId, name = Name, lev = Lev, power = Power, have_partners = HavePartners
            ,used_partners = UsedPartners, get_partner = GetPartners, get_gold = GetGold, get_high_recruit = GetHigh, get_crystal = GetCrystal, login_day = LoginDay
            ,acc_time = AccTime, channel = Channel} ->
            Now = date:unixtime(),
            StartTime = EndTime - ?day_s(7) + 1,
            MaxStarPartners = get_max_star_num(HavePartners),
            MostUsedPartners = [get_skin(Bid, HavePartners) || Bid <- [Bid1 ||{Bid1, _}<- lists:sublist(UsedPartners, 5)]],   %% 获取该Bid的英雄拥有的皮肤
            AveTime = round(AccTime/max(1, LoginDay)),
            TagList = role_weekly_lib:get_tag_list(Data, role_weekly_data:tag_list(), []),
            ExpireTime = Now + date:week_next_diff([1], {7, 59, 59}),
            Flag = util:if_true(lists:member(Channel, role_weekly_data:get_const(channel_list)), ?true, ?false),
            RankList = get_rank_list(Data, [], [arena_elite_lev, arena_cluster_rank, star_tower_rank, arena_score, endless_rank, sky_ladder_rank, cluster_champion_rank, arena_team_rank, element_rank, drama_rate]),
            {StartTime, EndTime, FaceId, Name, Lev, Power, TagList, MaxStarPartners, MostUsedPartners, length(GetPartners), RankList, GetGold, GetHigh, GetCrystal, LoginDay, AveTime, ExpireTime, Flag};
        {false, Reason} ->
            {false, Reason};
        _ ->
            {false, ?T("找不到数据")}
    end.

%% @doc GM请求发送全服周报邮件
gm_send_all_weekly_mail() ->
    Now = date:unixtime(),
    {{Y, Month, Day}, {_, _, _}} = date:seconds_to_datetime(Now),
    EndTime = Now + date:week_next_diff([7], {23, 59, 59}),
    mail:global_send(#gmail{id = {role_weekly_report, {Y, Month, Day}}, end_time = EndTime, subject = ?T("冒险周报"),
        content = util:fbin(?T("亲爱的冒险者大人，您上周的冒险周报已生成，可<div fontsize=24 fontcolor=#289b14 href='weekly'> 点击查看最新周报</div>，分享周报还可获得100钻石哦"), []),
        conds = [{minlev, role_weekly_data:get_const(min_lev)}, {reg_time_end, Now - ?day_s(role_weekly_data:get_const(min_reg_day))}, {logout_time_start, Now - ?day_s(role_weekly_data:get_const(max_logout_day))}, {platform_names_not, [<<"9377">>, <<"9377ios">>]}]}).

%% @doc GM请求给自己发送周报邮件
gm_send_weekly_mail(#role{id = Rid}) ->
    Now = date:unixtime(),
    EndTime = Now + date:week_next_diff([7], {23, 59, 59}),
    Content = util:fbin(?T("亲爱的冒险者大人，您上周的冒险周报已生成，可<div fontsize=24 fontcolor=#289b14 href='weekly'> 点击查看最新周报</div>，分享周报还可获得100钻石哦"), []),
    mail:send(Rid, {?T("冒险周报"), Content, [], [],  ?LS("周报邮件"), EndTime}),
    ok.

%% @doc 平台请求周报数据接口
get_weekly_data(RoleId) ->
    case role_weekly_mgr:get_last_week_data(RoleId) of
        Data = #role_weekly_report{end_time = EndTime, face_id = FaceId, name = Name, lev = Lev, power = Power, tag_list = TagList, have_partners = HavePartners
        ,used_partners = UsedPartners, get_partner = GetPartners, get_gold = GetGold, get_high_recruit = GetHigh, get_crystal = GetCrystal, login_day = LoginDay
        ,acc_time = AccTime, channel = Channel} ->
            Now = date:unixtime(),
            StartTime = EndTime - ?day_s(7) + 1,
            MaxStarPartners = get_max_star_num(HavePartners),
            MostUsedPartners = [get_skin(Bid, HavePartners) || Bid <- [Bid1 ||{Bid1, _}<- lists:sublist(UsedPartners, 5)]],   %% 获取该Bid的英雄拥有的皮肤
            AveTime = round(AccTime/max(1, LoginDay)),
            ExpireTime = Now + date:week_next_diff([1], {7, 59, 59}),
            Flag = util:if_true(lists:member(Channel, role_weekly_data:get_const(channel_list)), ?true, ?false),
            RankList = get_rank_list(Data, [], [arena_elite_lev, arena_cluster_rank, star_tower_rank, arena_score, endless_rank, sky_ladder_rank, cluster_champion_rank, arena_team_rank, element_rank, drama_rate]),
            {StartTime, EndTime, FaceId, Name, Lev, Power, TagList, MaxStarPartners, MostUsedPartners, length(GetPartners), RankList, GetGold, GetHigh, GetCrystal, LoginDay, AveTime, ExpireTime, Flag};
        {false, Reason} ->
            {false, Reason};
        _ ->
            {false, ?LS("找不到数据")}
    end.

%% @doc 平台调用发奖励接口
send_weekly_share_award(RoleId) ->
    Now = date:unixtime(),
    AwardList = sys_env:get(role_weekly_award_info, []),
    Item = role_weekly_data:get_const(share_reward_week),
    {MailAssets, MailItems} = format:split_assets_items(Item),
    Mail = {?T("冒险周报分享好礼"), ?T("亲爱的冒险者大人，这是您分享冒险周报获得的奖励，请查收！"), MailAssets, MailItems,  ?LS("冒险周报分享好礼"), ?day_s + Now},
    case lists:keyfind(RoleId, 1, AwardList) of
        {RoleId, LastTime, NextTime} when is_integer(LastTime) andalso is_integer(NextTime) andalso LastTime > 0 andalso NextTime > 0 ->
            case Now > NextTime of
                true ->
                    mail:send(RoleId, Mail),
                    NewAwardList = lists:keystore(RoleId, 1, AwardList, {RoleId, Now, Now + date:week_next_diff([1], {7, 59, 59})}),
                    sys_env:save(role_weekly_award_info, NewAwardList),
                    ok;
                _ ->
                    {false, ?LS("本周周报分享奖励已发放")}
            end;
        _ ->
            mail:send(RoleId, Mail),
            NewAwardList = lists:keystore(RoleId, 1, AwardList, {RoleId, Now, Now + date:week_next_diff([1], {7, 59, 59})}),
            sys_env:save(role_weekly_award_info, NewAwardList),
            ok
    end.

%% 获取玩家当前拥有的5~12星英雄当中最高的5个星级显示拥有数量
get_max_star_num(HavePartners) ->
    Fun = fun({_, _, Star, _, _, _, _}, Acc) when Star >= 5 ->
        OldNum = list_util:keyfind(Star, Acc, 0),
        NewAcc = lists:keystore(Star, 1, Acc, {Star, OldNum + 1}),
        NewAcc;
        (_, Acc) ->
            Acc
          end,
    List = lists:foldl(Fun, [], HavePartners),
    NewList = lists:sublist(lists:reverse(lists:keysort(1, List)), 5),
    NewList.

%% 获取该英雄拥有的皮肤
get_skin(Bid, HavePartners) ->
    List1 = [P || P = {_, Bid1, _, _, _, _, _}<- HavePartners, Bid1 =:= Bid],
    Fun = fun({_, _, _, _, _, CampType, UseSkin}, {Acc1, _Acc2}) ->
        case UseSkin > Acc1 of
            true ->
                {UseSkin, CampType};
            _ ->
                {Acc1, CampType}
        end
          end,
    {SkinId, CampType1}  = lists:foldl(Fun, {0, 0}, List1),
    {Bid, CampType1, SkinId}.

get_last_tag(_List, GetList, 0) ->
    GetList;
get_last_tag(List, GetList, Num) ->
    Tag = {Id, _} = util:rand_list(List, 2),
    get_last_tag(List -- [Tag], [Id | GetList], Num - 1).

%% 计算玩家获得的标签
get_tag_list(_Data, [], List) ->
    List1 = lists:sublist(lists:reverse(lists:keysort(2, List)), 8),
    List2 = [Id || {Id, _} <- List1],
    Fun = fun(Id, Acc) ->
        case Id < 1000 of
            true ->
                [role_weekly_data:get_tag_name(Id) | Acc];
            _ ->
                [role_weekly_data:get_limit_tag_name(Id) | Acc]
        end
          end,
    case length(List2) < 8 of
        true ->
            List3 = get_last_tag(role_weekly_data:limit_tag_list(), [], 8 - length(List2)),
            List4 = List2 ++ List3,
            List5 = lists:foldl(Fun, [], List4),
            List5;
        _ ->
            List6 = lists:foldl(Fun, [], List2),
            List6
    end;
get_tag_list(Data = #role_weekly_report{cluster_champion_rank = Rank}, [{Id, {evt_arena_champion_rank, N}, Flag} | T], List) ->
    NewList =
    case Rank >= N of
        true ->
            [{Id, Flag} | List];
        _ ->
            List
    end,
    get_tag_list(Data, T, NewList);
get_tag_list(Data = #role_weekly_report{arena_team_rank = Rank}, [{Id, {evt_arena_team_rank, N}, Flag} | T], List) ->
    NewList =
        case Rank >= N of
            true ->
                [{Id, Flag} | List];
            _ ->
                List
        end,
    get_tag_list(Data, T, NewList);
get_tag_list(Data = #role_weekly_report{arena_elite_lev = Lev}, [{Id, {evt_arena_elite_lev, N}, Flag} | T], List) ->
    NewList =
        case Lev >= N of
            true ->
                [{Id, Flag} | List];
            _ ->
                List
        end,
    get_tag_list(Data, T, NewList);
get_tag_list(Data = #role_weekly_report{login_day = Day}, [{Id, {evt_login_day, N}, Flag} | T], List) ->
    NewList =
        case Day >= N of
            true ->
                [{Id, Flag} | List];
            _ ->
                List
        end,
    get_tag_list(Data, T, NewList);
get_tag_list(Data = #role_weekly_report{get_partner = Partners}, [{Id, {evt_get_partner, N}, Flag} | T], List) ->
    NewList =
        case length(Partners) >= N of
            true ->
                [{Id, Flag} | List];
            _ ->
                List
        end,
    get_tag_list(Data, T, NewList);
get_tag_list(Data = #role_weekly_report{get_high_recruit = Num}, [{Id, {evt_get_high_recruit, N}, Flag} | T], List) ->
    NewList =
        case Num >= N of
            true ->
                [{Id, Flag} | List];
            _ ->
                List
        end,
    get_tag_list(Data, T, NewList);
get_tag_list(Data = #role_weekly_report{get_crystal = Num}, [{Id, {evt_get_crystal, N}, Flag} | T], List) ->
    NewList =
        case Num >= N of
            true ->
                [{Id, Flag} | List];
            _ ->
                List
        end,
    get_tag_list(Data, T, NewList);
get_tag_list(Data = #role_weekly_report{get_gold = Num}, [{Id, {evt_get_gold, N}, Flag} | T], List) ->
    NewList =
        case Num >= N of
            true ->
                [{Id, Flag} | List];
            _ ->
                List
        end,
    get_tag_list(Data, T, NewList);
get_tag_list(Data = #role_weekly_report{element_rank = Num}, [{Id, {evt_element_rank, N}, Flag} | T], List) ->
    NewList =
        case Num >= N of
            true ->
                [{Id, Flag} | List];
            _ ->
                List
        end,
    get_tag_list(Data, T, NewList);
get_tag_list(Data = #role_weekly_report{power = Num}, [{Id, {evt_power, N}, Flag} | T], List) ->
    NewList =
        case Num >= N of
            true ->
                [{Id, Flag} | List];
            _ ->
                List
        end,
    get_tag_list(Data, T, NewList);
get_tag_list(Data = #role_weekly_report{arena_cluster_rank = Num}, [{Id, {evt_arena_cluster_rank, N}, Flag} | T], List) ->
    NewList =
        case Num >= N of
            true ->
                [{Id, Flag} | List];
            _ ->
                List
        end,
    get_tag_list(Data, T, NewList);
get_tag_list(Data = #role_weekly_report{have_partners = Partners}, [{Id, {evt_have_star_partner_num, S, N}, Flag} | T], List) ->
    Fun = fun({_, _, Star, _, _, _, _}, Acc) ->
        case Star >= S of
            true ->
                Acc + 1;
            _ ->
                Acc
        end
    end,
    Num = lists:foldl(Fun, 0, Partners),
    NewList =
        case Num >= N of
            true ->
                [{Id, Flag} | List];
            _ ->
                List
        end,
    get_tag_list(Data, T, NewList);
get_tag_list(Data = #role_weekly_report{used_partners = Partners}, [{Id, {evt_used_partner, Bid}, Flag} | T], List) ->
    NewList =
        case lists:keymember(Bid, 1, lists:sublist(Partners, 5)) of     %% 最常使用的前五名是否有
            true ->
                [{Id, Flag} | List];
            _ ->
                List
        end,
    get_tag_list(Data, T, NewList);
get_tag_list(Data = #role_weekly_report{get_sprite = SpriteList}, [{Id, {evt_get_sprite, Q, N}, Flag} | T], List) ->
    Fun = fun(Bid, Acc) ->
        case item_data:get(Bid) of
            #item_base{type = ?item_type_sprite, quality = Quality} ->
                case Quality =:= Q of
                    true ->
                        Acc + 1;
                    _ ->
                        Acc
                end;
            _ ->
                Acc
        end
    end,
    Num = lists:foldl(Fun, 0, SpriteList),
    NewList =
        case Num >= N of
            true ->
                [{Id, Flag} | List];
            _ ->
                List
        end,
    get_tag_list(Data, T, NewList);
get_tag_list(Data = #role_weekly_report{send_point = Num}, [{Id, {evt_send_point, N}, Flag} | T], List) ->
    NewList =
        case Num >= N of
            true ->
                [{Id, Flag} | List];
            _ ->
                List
        end,
    get_tag_list(Data, T, NewList);
get_tag_list(Data, [H | T], List) ->
    ?DEBUG("配置了未经处理的标签~w", [H]),
    get_tag_list(Data, T, List).

%% 获取超越全服活跃玩家的百分比最大的N个
get_rank_list(_, List, []) ->
    [{Name, Type, Rank, Percent} || {Name, Type, _, Percent, Rank}<- lists:sublist(lists:reverse(lists:keysort(3, List)), role_weekly_data:get_const(show_beyond_num)), Rank =/= 0];
get_rank_list(Data, List, [H | T]) ->
    NewList = case get_rank_list(Data, H) of
                  Ele when is_tuple(Ele) ->
                      [Ele | List];
                  _ ->
                      List
              end,
    get_rank_list(Data, NewList, T).

get_rank_list(#role_weekly_report{arena_elite_lev = Lev}, arena_elite_lev) ->
    AliveNum = role_weekly_mgr:get_type_alive_num(arena_elite_lev),
    Fun = fun(#role_weekly_report{arena_elite_lev = ALev}, Acc) ->
        case ALev >= Lev of
            true ->
                Acc + 1;
            _ ->
                Acc
        end
          end,
    NewAcc = ets:foldl(Fun, 1, role_weekly_report),
    Coe = role_weekly_data:get_const(arena_elite_lev_coe),
    Percent = util:if_true(Lev =:= 0, 0, round((max(0, AliveNum - NewAcc)/AliveNum) * 100)),
    CoePercent = Percent * Coe,     %%  排序系数 = 超越百分比 * 系数
    {?T("超凡段位赛"), ?T("段位"), CoePercent, Percent, Lev};
get_rank_list(#role_weekly_report{arena_cluster_rank = Rank}, arena_cluster_rank) ->
    AliveNum = role_weekly_mgr:get_type_alive_num(arena_cluster_rank),
    Fun = fun(#role_weekly_report{arena_cluster_rank = ARank}, Acc) ->
        case ARank =< Rank andalso ARank =/= 0 of
            true ->
                Acc + 1;
            _ ->
                Acc
        end
          end,
    NewAcc = ets:foldl(Fun, 1, role_weekly_report),
    Coe = role_weekly_data:get_const(arena_cluster_rank_coe),
    Percent = util:if_true(Rank =:= 0, 0, round((max(0, AliveNum - NewAcc)/AliveNum) * 100)),
    CoePercent = Percent * Coe,     %%  排序系数 = 超越百分比 * 系数
    {?T("跨服竞技场"), ?T("排名"),  CoePercent, Percent, Rank};
get_rank_list(#role_weekly_report{star_tower_rank = Rank}, star_tower_rank) ->
    AliveNum = role_weekly_mgr:get_type_alive_num(star_tower_rank),
    Coe = role_weekly_data:get_const(star_tower_rank_coe),
    Percent = util:if_true(Rank =:= 0, 0, round((max(0, AliveNum - Rank)/AliveNum) * 100)),
    CoePercent = Percent * Coe,     %%  排序系数 = 超越百分比 * 系数
    {?T("试炼塔"), ?T("排名"), CoePercent, Percent, Rank};
get_rank_list(#role_weekly_report{rid = {Rid, _}, arena_score = _Score}, arena_score) ->
    Rank = arena_lib:role_rank(Rid),
    AliveNum = role_weekly_mgr:get_type_alive_num(arena_score),
    Coe = role_weekly_data:get_const(arena_score_coe),
    Percent = util:if_true(Rank =:= 0, 0, round((max(0, AliveNum - Rank)/AliveNum) * 100)),
    CoePercent = Percent * Coe,     %%  排序系数 = 超越百分比 * 系数
    {?T("竞技场"), ?T("排名"), CoePercent, Percent, Rank};
get_rank_list(#role_weekly_report{endless_rank = Rank}, endless_rank) ->
    AliveNum = role_weekly_mgr:get_type_alive_num(endless_rank),
    Coe = role_weekly_data:get_const(endless_rank_coe),
    Percent = util:if_true(Rank =:= 0, 0, round((max(0, AliveNum - Rank)/AliveNum) * 100)),
    CoePercent = Percent * Coe,     %%  排序系数 = 超越百分比 * 系数
    {?T("无尽试炼"), ?T("排名"), CoePercent, Percent, Rank};
get_rank_list(#role_weekly_report{sky_ladder_rank = Rank}, sky_ladder_rank) ->
    AliveNum = role_weekly_mgr:get_type_alive_num(sky_ladder_rank),
    Fun = fun(#role_weekly_report{sky_ladder_rank = ARank}, Acc) ->
        case ARank =< Rank andalso ARank =/= 0 of
            true ->
                Acc + 1;
            _ ->
                Acc
        end
          end,
    NewAcc = ets:foldl(Fun, 1, role_weekly_report),
    Coe = role_weekly_data:get_const(sky_ladder_rank_coe),
    Percent = util:if_true(Rank =:= 0, 0, round((max(0, AliveNum - NewAcc)/AliveNum) * 100)),
    CoePercent = Percent * Coe,     %%  排序系数 = 超越百分比 * 系数
    {?T("跨服天梯"), ?T("排名"), CoePercent, Percent, Rank};
get_rank_list(#role_weekly_report{cluster_champion_rank = Rank}, cluster_champion_rank) ->
    AliveNum = role_weekly_mgr:get_type_alive_num(cluster_champion_rank),
    Fun = fun(#role_weekly_report{sky_ladder_rank = ARank}, Acc) ->
        case ARank =< Rank andalso ARank =/= 0 of
            true ->
                Acc + 1;
            _ ->
                Acc
        end
          end,
    NewAcc = ets:foldl(Fun, 1, role_weekly_report),
    Coe = role_weekly_data:get_const(cluster_champion_rank_coe),
    Percent = util:if_true(Rank =:= 0, 0, round((max(0, AliveNum - NewAcc)/AliveNum) * 100)),
    CoePercent = Percent * Coe,     %%  排序系数 = 超越百分比 * 系数
    {?T("周冠军赛"), ?T("排名"), CoePercent, Percent, Rank};
get_rank_list(#role_weekly_report{arena_team_rank = Rank}, arena_team_rank) ->
    AliveNum = role_weekly_mgr:get_type_alive_num(arena_team_rank),
    Fun = fun(#role_weekly_report{sky_ladder_rank = ARank}, Acc) ->
        case ARank =< Rank andalso ARank =/= 0 of
            true ->
                Acc + 1;
            _ ->
                Acc
        end
          end,
    NewAcc = ets:foldl(Fun, 1, role_weekly_report),
    Coe = role_weekly_data:get_const(arena_team_rank_coe),
    Percent = util:if_true(Rank =:= 0, 0, round((max(0, AliveNum - NewAcc)/AliveNum) * 100)),
    CoePercent = Percent * Coe,     %%  排序系数 = 超越百分比 * 系数
    {?T("组队竞技场"), ?T("排名"), CoePercent, Percent, Rank};
get_rank_list(#role_weekly_report{element_rank = Rank0}, element_rank) ->
    Rank = util:if_true(is_integer(Rank0), Rank0, 0),
    AliveNum = role_weekly_mgr:get_type_alive_num(element_rank),
    Coe = role_weekly_data:get_const(element_rank_coe),
    Percent = util:if_true(Rank =:= 0, 0, round((max(0, AliveNum - Rank)/AliveNum) * 100)),
    CoePercent = Percent * Coe,     %%  排序系数 = 超越百分比 * 系数
    {?T("元素圣殿"), ?T("排名"), CoePercent, Percent, Rank};
get_rank_list(#role_weekly_report{drama_rate = Rank}, drama_rate) ->
    AliveNum = role_weekly_mgr:get_type_alive_num(drama_rate),
    Coe = role_weekly_data:get_const(drama_rate_coe),
    Percent = util:if_true(Rank =:= 0, 0, round((max(0, AliveNum - Rank)/AliveNum) * 100)),
    CoePercent = Percent * Coe,     %%  排序系数 = 超越百分比 * 系数
    {?T("剧情关卡"), ?T("排名"), CoePercent, Percent, Rank};
get_rank_list(_Data,  _) ->
    false.



