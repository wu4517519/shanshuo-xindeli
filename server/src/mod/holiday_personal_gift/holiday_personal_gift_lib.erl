%%----------------------------------------------------
%% 个人推送礼包
%%
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(holiday_personal_gift_lib).
%% API
-export([
    calculate/1,
    ref_center_max_score/1,
    get_max/1,
    calc_personal_score/1,
    get_standard_score/4,
    calc_lable/2
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday_personal_gift.hrl").
-include("formation.hrl").
-include("partner.hrl").
-include("item.hrl").
-include("hallows.hrl").
-include("halidom.hrl").
-include("guild_skill.hrl").
-include("vip.hrl").

%% @doc 活动开启条件
-spec calculate(#role{}) -> {boolean(), pos_integer(), pos_integer()}.
calculate(Role = #role{name = Name, id = Id, m_vip = #m_vip{lev = VipLev}}) ->
    WorldLev = world_lev:get_world_lev(),
    PersonalScore = calc_personal_score(Role),
    VipRange = holiday_personal_gift_data:vip_range(),
    Range = get_diff1(VipLev, VipRange),
    VipId = holiday_personal_gift_data:vip_id(Range),
    StandardScore = get_standard_score(?personal_score_all, WorldLev, VipLev, []),
%%    ?INFO("角色名：~ts，Id:~w, 个人评分：~w, 标准分：~w  .~n",[Name, Id, PersonalScore, StandardScore]),    %% 打印玩家个人评分和标准分
    case length(StandardScore) =/= 0 of
        true ->
            Lables = calc_lable(StandardScore, PersonalScore),
%%            ?INFO("角色名：~ts，Id:~w, 标签：~w  .~n",[Name, Id, Lables]),    %% 打印玩家标签
%%            case lists:sublist(Lables, 1) of
%%                [{Lable1, _, _}] ->
%%                    case holiday_personal_gift_data:award({Lable1, VipId}) of
%%                        {AwardId, LimitCount, MinLev, MaxLev} when (WorldLev >= MinLev andalso WorldLev =< MaxLev) ->
%%                            {true, AwardId, LimitCount};
%%                        _ ->
%%                            {false, 0, 0}
%%                    end;
%%                _ ->
%%                    {false, 0, 0}
%%            end;
            do_calculate(Lables, VipId, WorldLev);
        _ ->
            {false, 0, 0, 0, 0}
    end.
do_calculate([], _VipId, _WorldLev) ->
    {false, 0, 0, 0, 0};
do_calculate([{Lable1, Diff, _} | Lables], VipId, WorldLev) ->
    case holiday_personal_gift_data:award({Lable1, VipId}) of
        {AwardId, LimitCount, MinLev, MaxLev} when (WorldLev >= MinLev andalso WorldLev =< MaxLev) ->
            {true, AwardId, LimitCount, Lable1, Diff};
        _ ->
            do_calculate(Lables, VipId, WorldLev)
    end;
do_calculate([_Err | Lables], VipId, WorldLev) ->
    ?ERR("个人推送礼包出现未知的数据:~w", [_Err]),
    do_calculate(Lables, VipId, WorldLev).

%% @doc 计算玩家评分，更新中央服最高评分
ref_center_max_score(Role = #role{ m_vip = #m_vip{lev = VipLev}}) ->
    WorldLev = world_lev:get_world_lev(),
    PersonalScore = calc_personal_score(Role),
    do_ref_center_max_score(PersonalScore, WorldLev, VipLev).

do_ref_center_max_score([], _WorldLev, _VipLev) ->
    ok;
do_ref_center_max_score([{Type, Score} |Others], WorldLev, VipLev) ->
    local_ref_max({WorldLev, VipLev, Type, Score}),
    do_ref_center_max_score(Others, WorldLev, VipLev).

local_ref_max({WorldLev, VipLev, Type, Score}) ->
    case ets:lookup(local_personal_gift_score, {WorldLev, VipLev, Type}) of
        [{_, {Type, LocalScore}} | _] when Score > LocalScore ->
            d_ets_lib:save_d_ets(local_personal_gift_score, {{WorldLev, VipLev, Type}, {Type, Score}}),
            big_world_lib:cast(center, c_holiday_personal_gift_mgr, info, [{ref_center, WorldLev, VipLev, Type, Score}]);
        [] ->
            d_ets_lib:save_d_ets(local_personal_gift_score, {{WorldLev, VipLev, Type}, {Type, Score}}),
            big_world_lib:cast(center, c_holiday_personal_gift_mgr, info, [{ref_center, WorldLev, VipLev, Type, Score}]);
        _ ->
            skip
    end,
    ok.

%%apply_ref_max({WorldLev, VipLev, Type, Score}) ->
%%    case ets:lookup(personal_gift_score, {WorldLev, VipLev, Type}) of
%%        [{_, {Type, LocalScore}} | _] when Score > LocalScore ->
%%            d_ets_lib:save_d_ets(personal_gift_score, {{WorldLev, VipLev, Type}, {Type, Score}}),
%%            big_world_lib:cast(all, holiday_personal_gift_mgr, info, {WorldLev, VipLev, Type, Score});
%%        [] ->
%%            d_ets_lib:save_d_ets(personal_gift_score, {{WorldLev, VipLev, Type}, {Type, Score}}),
%%            big_world_lib:cast(all, holiday_personal_gift_mgr, info, {WorldLev, VipLev, Type, Score});
%%        _ ->
%%            skip
%%    end,
%%    ok.

%% @doc 从中央服获取符合条件的标准分[{项目，分数}|...]
-spec get_standard_score(list(), pos_integer(), #role{}, list()) -> list().
get_standard_score([], _WorldLev, _VipLev, List) ->
    List;
get_standard_score([Type | T], WorldLev, VipLev, List) ->
    [{Min, Max}] = case holiday_personal_gift_data:lev_range(Type) of
                       [{Min1, Max1}] ->
                           [{Min1, Max1}];
                       _ ->
                           [{0, 0}]
                   end,
    {_, Score} = case get_max({WorldLev - Min + 1, WorldLev + Max, VipLev, Type, 0}) of
                     {Type, MaxScore} ->
                         {Type, MaxScore};
                     _ ->
                         {Type, 0}
                 end,
    case Score > 0 of
        true ->
            get_standard_score(T, WorldLev, VipLev, [{Type, Score} | List]);
        _ ->
            get_standard_score(T, WorldLev, VipLev, List)
    end.

%% @doc 世界等级匹配范围内取最大的值
get_max({WorldLev, MaxWorldLev, _VipLev, Type, MaxScore}) when WorldLev > MaxWorldLev ->
    {Type, MaxScore};
get_max({WorldLev, MaxWorldLev, VipLev, Type, MaxScore}) ->
    case ets:lookup(local_personal_gift_score, {WorldLev, VipLev, Type}) of
        [{_, {_, Score}} | _] when Score > MaxScore ->
            get_max({WorldLev+1, MaxWorldLev, VipLev, Type, Score});
        _ ->
            get_max({WorldLev+1, MaxWorldLev, VipLev, Type, MaxScore})
    end.

%% @doc 计算各项个人评分[{项目，分数}|...]
-spec calc_personal_score(#role{}) -> list().
calc_personal_score(Role) ->
    do_calc_personal_score(?personal_score_all, Role, []).

do_calc_personal_score([], _Role, PersonalScore) ->
    PersonalScore;
do_calc_personal_score([?personal_star_score | Others], Role = #role{}, PersonalScore) ->
    PartnerList = get_partners(Role),
    ScoreList = [holiday_personal_gift_data:partner_score({Bid, Star}) || #partner{bid = Bid, star = Star} <- PartnerList],
    do_calc_personal_score(Others, Role, [{?personal_star_score, lists:sum(ScoreList)} | PersonalScore]);
do_calc_personal_score([?personal_eqm_score | Others], Role = #role{}, PersonalScore) ->
    PartnerList = get_partners(Role),
    Eqms = [Eqm || #partner{eqm = Eqm} <- PartnerList],
    ScoreList = [holiday_personal_gift_data:eqm_score(SetId) || #item{base_id = SetId} <- lists:flatten(Eqms)],
    do_calc_personal_score(Others, Role, [{?personal_eqm_score, lists:sum(ScoreList)} | PersonalScore]);
do_calc_personal_score([?personal_holy_eqm_score | Others], Role = #role{}, PersonalScore) ->
    PartnerList = get_partners(Role),
    Eqms = [Eqm || #partner{holy_eqm = Eqm} <- PartnerList],
    SetIds = [{SetId, item_data:get_star_jie(Bid), list_util:keyfind(?item_extra_holy_eqm_actual_ref_time, Extra, 0)} || #item{set_id = SetId, base_id = Bid, extra = Extra} <- lists:flatten(Eqms)],
    Fun1 = fun({SetId, Star, Jie}) ->
        case holiday_personal_gift_data:holy_eqm_score({SetId, Star, Jie}) of
            Score when Score =/= 0 ->
                Score;
            _ ->
                holiday_personal_gift_data:holy_eqm_score({SetId, 6, 2})    %% 目前外服神装最高到六星，若超过，则取六星分数
        end
          end,
    Fun2 = fun({SetId, Star, Jie}) ->
        case holiday_personal_gift_data:holy_eqm_one_score({SetId, Star, Jie}) of
            Score when Score =/= 0 ->
                Score;
            _ ->
                holiday_personal_gift_data:holy_eqm_one_score({SetId, 6, 2})    %% 目前外服神装最高到六星，若超过，则取六星分数
        end
           end,
    ScoreList = [Fun1({SetId, Star, Jie}) + RefTime * Fun2({SetId, Star, Jie}) || {SetId, {Star, Jie}, RefTime} <- SetIds],
    do_calc_personal_score(Others, Role, [{?personal_holy_eqm_score, lists:sum(ScoreList)} | PersonalScore]);
do_calc_personal_score([?personal_aftifact_score | Others], Role = #role{}, PersonalScore) ->
    PartnerList = get_partners(Role),
    Artifacts = [Artifact || #partner{artifacts = Artifact} <- PartnerList],
    ScoreList = [holiday_personal_gift_data:aftifact_score(Bid) || {_, #item{base_id = Bid}} <- lists:flatten(Artifacts)],
    do_calc_personal_score(Others, Role, [{?personal_aftifact_score, lists:sum(ScoreList)} | PersonalScore]);
do_calc_personal_score([?personal_skill_score | Others], Role = #role{}, PersonalScore) ->
    PartnerList = get_partners(Role),
    Skills = [Skill || #partner{dower_skill = Skill} <- PartnerList],
    ScoreList = [holiday_personal_gift_data:skill_score(SkillId) || {_, SkillId} <- lists:flatten(Skills)],
    do_calc_personal_score(Others, Role, [{?personal_skill_score, lists:sum(ScoreList)} | PersonalScore]);
do_calc_personal_score([?personal_hallow_lev_score | Others], Role = #role{m_hallows = #m_hallows{hallows_list = HallowsList}}, PersonalScore) ->
    ScoreList = [holiday_personal_gift_data:hallow_lev_score(Step) + Lucky || #hallows{step = Step, lucky = Lucky} <- HallowsList],
    do_calc_personal_score(Others, Role, [{?personal_hallow_lev_score, lists:sum(ScoreList)} | PersonalScore]);
do_calc_personal_score([?personal_hallow_refine_score | Others], Role = #role{m_hallows = #m_hallows{hallows_list = HallowsList}}, PersonalScore) ->
    ScoreList = [holiday_personal_gift_data:hallow_lev_score(RefineLev) || #hallows{refine_lev = RefineLev} <- HallowsList],
    do_calc_personal_score(Others, Role, [{?personal_hallow_refine_score, lists:sum(ScoreList)} | PersonalScore]);
do_calc_personal_score([?personal_halidom_score | Others], Role = #role{m_halidom = #m_halidom{list = List}}, PersonalScore) ->
    Levs = [Lev || #halidom{lev = Lev} <- List],
    case length(Levs) =:= 0 of
        true ->
            do_calc_personal_score(Others, Role, [{?personal_halidom_score, 0} | PersonalScore]);
        _ ->
            do_calc_personal_score(Others, Role, [{?personal_halidom_score, holiday_personal_gift_data:halidom_score(lists:max(Levs))} | PersonalScore])
    end;
do_calc_personal_score([?personal_guild_skill_score | Others], Role = #role{m_guild_skill = #m_guild_skill{groups = GroupList}}, PersonalScore) ->
    Fun = fun(SkillIds, Group) ->
        case length(SkillIds) =:= 0 of
            true ->
                {6, (Group rem 1000) - 1};
            _ ->
                {length(SkillIds), Group rem 1000}
        end
        end,
    SkillLevs = [Fun(SkillIds, Group) || #guild_skill_group{skill_ids = SkillIds, group_id = Group} <- GroupList],
    ScoreList = [holiday_personal_gift_data:guild_skill_score({Id, Group}) || {Id, Group} <- SkillLevs],
    do_calc_personal_score(Others, Role, [{?personal_guild_skill_score, lists:sum(ScoreList)} | PersonalScore]).

%% @doc 获取剧情推图阵容
get_partners(Role) ->
    #formation_sys{pos_info = PosInfo} = formation:get_sys_formation(Role, ?FORMATION_SYS_TYPE_CHAPTER),
    Ids = [IdT || #formation_pos{id = IdT} <- PosInfo],
    PartnerList = [partner_lib:get_partner(Role, Id) || Id <- Ids, partner_lib:get_partner(Role, Id) =/= false],
    PartnerList.

%% @doc 计算差异比,获得符合条件的标签
-spec calc_lable(list(), list()) -> list().
calc_lable(StandardScore, PersonalScore) ->
    do_calc_lable(PersonalScore, StandardScore, []).

do_calc_lable([], _StandardScore, Lables) ->
    list_util:mkeysort2([{r,2},{s,3}], Lables);  %% 根据差异比从大到小和预设的技能顺序排列标签。
do_calc_lable([{?personal_star_score, PScore} | Others], StandardScore, Lables) ->
    SScore = list_util:keyfind(?personal_star_score, StandardScore, 1),
    Diff = max((SScore - PScore)/SScore, 0)*100,
    DiffList = holiday_personal_gift_data:partner_star_list(),
    case get_diff(Diff, DiffList) of
        RightDiff = {_, _} ->
            {Id, _} = holiday_personal_gift_data:partner_star_lable(RightDiff),
            do_calc_lable(Others, StandardScore, [{Id, Diff, 1} | Lables]);
        _ ->
            do_calc_lable(Others, StandardScore, Lables)
    end;
do_calc_lable([{?personal_eqm_score, PScore} | Others], StandardScore, Lables) ->
    SScore = list_util:keyfind(?personal_eqm_score, StandardScore, 1),
    Diff = max((SScore - PScore)/SScore, 0)*100,
    DiffList = holiday_personal_gift_data:eqm_list(),
    case get_diff(Diff, DiffList) of
        RightDiff = {_, _} ->
            {Id, _} = holiday_personal_gift_data:eqm_lable(RightDiff),
            do_calc_lable(Others, StandardScore, [{Id, Diff, 9} | Lables]);
        _ ->
            do_calc_lable(Others, StandardScore, Lables)
    end;
do_calc_lable([{?personal_holy_eqm_score, PScore} | Others], StandardScore, Lables) ->
    SScore = list_util:keyfind(?personal_holy_eqm_score, StandardScore, 1),
    Diff = max((SScore - PScore)/SScore, 0)*100,
    DiffList = holiday_personal_gift_data:holy_eqm_list(),
    case get_diff(Diff, DiffList) of
        RightDiff = {_, _} ->
            {Id, _} = holiday_personal_gift_data:holy_eqm_lable(RightDiff),
            do_calc_lable(Others, StandardScore, [{Id, Diff, 2} | Lables]);
        _ ->
            do_calc_lable(Others, StandardScore, Lables)
    end;
do_calc_lable([{?personal_aftifact_score, PScore} | Others], StandardScore, Lables) ->
    SScore = list_util:keyfind(?personal_aftifact_score, StandardScore, 1),
    Diff = max((SScore - PScore)/SScore, 0)*100,
    DiffList = holiday_personal_gift_data:aftifact_list(),
    case get_diff(Diff, DiffList) of
        RightDiff = {_, _} ->
            {Id, _} = holiday_personal_gift_data:aftifact_lable(RightDiff),
            do_calc_lable(Others, StandardScore, [{Id, Diff, 3} | Lables]);
        _ ->
            do_calc_lable(Others, StandardScore, Lables)
    end;
do_calc_lable([{?personal_skill_score, PScore} | Others], StandardScore, Lables) ->
    SScore = list_util:keyfind(?personal_skill_score, StandardScore, 1),
    Diff = max((SScore - PScore)/SScore, 0)*100,
    DiffList = holiday_personal_gift_data:skill_list(),
    case get_diff(Diff, DiffList) of
        RightDiff = {_, _} ->
            {Id, _} = holiday_personal_gift_data:skill_lable(RightDiff),
            do_calc_lable(Others, StandardScore, [{Id, Diff, 6} | Lables]);
        _ ->
            do_calc_lable(Others, StandardScore, Lables)
    end;
do_calc_lable([{?personal_hallow_lev_score, PScore} | Others], StandardScore, Lables) ->
    SScore = list_util:keyfind(?personal_hallow_lev_score, StandardScore, 1),
    Diff = max((SScore - PScore)/SScore, 0)*100,
    DiffList = holiday_personal_gift_data:hallow_lev_list(),
    case get_diff(Diff, DiffList) of
        RightDiff = {_, _} ->
            {Id, _} = holiday_personal_gift_data:hallow_lev_lable(RightDiff),
            do_calc_lable(Others, StandardScore, [{Id, Diff, 5} | Lables]);
        _ ->
            do_calc_lable(Others, StandardScore, Lables)
    end;
do_calc_lable([{?personal_hallow_refine_score, PScore} | Others], StandardScore, Lables) ->
    SScore = list_util:keyfind(?personal_hallow_refine_score, StandardScore, 1),
    Diff = max((SScore - PScore)/SScore, 0)*100,
    DiffList = holiday_personal_gift_data:hallow_refine_list(),
    case get_diff(Diff, DiffList) of
        RightDiff = {_, _} ->
            {Id, _} = holiday_personal_gift_data:hallow_refine_lable(RightDiff),
            do_calc_lable(Others, StandardScore, [{Id, Diff, 4} | Lables]);
        _ ->
            do_calc_lable(Others, StandardScore, Lables)
    end;
do_calc_lable([{?personal_halidom_score, PScore} | Others], StandardScore, Lables) ->
    SScore = list_util:keyfind(?personal_halidom_score, StandardScore, 1),
    Diff = max((SScore - PScore)/SScore, 0)*100,
    DiffList = holiday_personal_gift_data:halidom_list(),
    case get_diff(Diff, DiffList) of
        RightDiff = {_, _} ->
            {Id, _} = holiday_personal_gift_data:halidom_lable(RightDiff),
            do_calc_lable(Others, StandardScore, [{Id, Diff, 7} | Lables]);
        _ ->
            do_calc_lable(Others, StandardScore, Lables)
    end;
do_calc_lable([{?personal_guild_skill_score, PScore} | Others], StandardScore, Lables) ->
    SScore = list_util:keyfind(?personal_guild_skill_score, StandardScore, 1),
    Diff = max((SScore - PScore)/SScore, 0)*100,
    DiffList = holiday_personal_gift_data:guild_skill_list(),
    case get_diff(Diff, DiffList) of
        RightDiff = {_, _} ->
            {Id, _} = holiday_personal_gift_data:guild_skill_lable(RightDiff),
            do_calc_lable(Others, StandardScore, [{Id, Diff, 8} | Lables]);
        _ ->
            do_calc_lable(Others, StandardScore, Lables)
    end.

%% @doc 获取差异比对应的标签
get_diff(_Diff, []) ->
    undefined;
get_diff(Diff, [{Min, Max} | Others]) ->
    case Diff >= Min andalso Diff < Max of
        true ->
            {Min, Max};
        _ ->
            get_diff(Diff, Others)
    end;
get_diff(Diff, [_ | Others]) ->
    get_diff(Diff, Others).

%% @doc 获取Vip分组id
get_diff1(_Range, []) ->
    undefined;
get_diff1(Range, [{Min, Max} | Others]) ->
    case Range >= Min andalso Range =< Max of
        true ->
            {Min, Max};
        _ ->
            get_diff(Range, Others)
    end;
get_diff1(Range, [_ | Others]) ->
    get_diff(Range, Others).

