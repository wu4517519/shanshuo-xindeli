%%----------------------------------------------------
%% 我要变强
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(stronger_lib).
-export([
    calc_score/2
    ,find/2
]).
-include("common.hrl").
-include("role.hrl").
-include("partner.hrl").
-include("item.hrl").
-include("star.hrl").
-include("hallows.hrl").

%% @doc  查找最强英雄信息
find(Role, PartnerId) ->
    case partner_lib:get_partner(Role, PartnerId) of
        #partner{score_lists = List1, star = Lev, bid = Id} ->
            List2T = stronger_mgr:get_stronger_score(Id),
            List2 = [{Type, list_util:keyfind(Type, List2T, 0)} || Type <- ?partner_score_all],
            ConScorList = stronger_data:get_score_list(),
            PushList1 = [{ScoreIdT, list_util:keyfind(ScoreIdT, List1, 0)} || {ScoreIdT, Star, _} <- ConScorList, Star == Lev],
            ListT = [{ScoreId, Score} || {ScoreId, Star, Score} <- ConScorList, Star == Lev],
            List = ref_list(List2, ListT, []),
            {PushList1, List, Id};
        _ ->
            {[], [], 0}
    end.

ref_list([], _ListT, L) ->
    L;
ref_list([{Id, Score}|List], ListT, L) ->
    case lists:keyfind(Id, 1, ListT) of
        {Id, Score2} when Score2>Score ->
            ref_list(List, ListT, [{Id, Score2}|L]);
        _ ->
            ref_list(List, ListT, [{Id, Score}|L])
    end.

%% @doc 计算我要变强数据
-spec calc_score(#role{}, #partner{}) -> list().
calc_score(Role, P) ->
    do_calc_score(?partner_score_all, Role, P, []).

do_calc_score([?partner_score_l | Other], Role, P = #partner{lev = Lev}, L) ->
    Score = stronger_data:get_lev_score(Lev),
    do_calc_score(Other, Role, P, [{?partner_score_l, Score} | L]);
do_calc_score([?partner_score_2 | Other], Role, P = #partner{eqm = Eqm}, L) ->
    EqmAttr = lists:flatten([EqmMain++EqmAttrT||#item{main_attr = EqmMain, attr = EqmAttrT}<-Eqm]),
    EqmSetAttr = partner_eqm:get_set_attr(P),
    Power = partner_base_power(EqmAttr ++ EqmSetAttr) div 1000,
    Score = util:ceil(Power * stronger_data:get_constant(partner_eqm1) * 0.001),
    do_calc_score(Other, Role, P, [{?partner_score_2, Score} | L]);
do_calc_score([?partner_score_3 | Other], Role, P = #partner{star = Star}, L) ->
    Score = stronger_data:get_star_score(Star),
    do_calc_score(Other, Role, P, [{?partner_score_3, Score} | L]);
do_calc_score([?partner_score_4 | Other], Role, P = #partner{break_lev = BreakLev}, L) ->
    Score = stronger_data:get_break_lev_score(BreakLev),
    do_calc_score(Other, Role, P, [{?partner_score_4, Score} | L]);
do_calc_score([?partner_score_5 | Other], Role, P, L) ->
    {_, _, _, #{hallows_id := HallowsId}} = formation_lib:combat_formation_info(Role),
    Score =
    case hallows:get_hallows(Role, HallowsId) of
        #hallows{step = Step, skill = Skills} ->
            Score1 = stronger_data:get_hallows_step_score(Step),
            Score2 =
            case lists:keyfind(1, #hallows_skill.pos, Skills) of
                #hallows_skill{lev = Lev} ->
                    stronger_data:get_hallows_skill_score(Lev);
                _ -> 0
            end,
            Score1 + Score2;
        _ -> 0
    end,
    do_calc_score(Other, Role, P, [{?partner_score_5, Score} | L]);
do_calc_score([?partner_score_6 | Other], Role, P, L) ->
    Attr = guild_skill:calc_attr(Role, P),
    Power = partner_base_power(Attr) div 1000,
    Score = util:ceil(Power * stronger_data:get_constant(guild_skill) * 0.001),
    do_calc_score(Other, Role, P, [{?partner_score_6, Score} | L]);
do_calc_score([?partner_score_7 | Other], Role, P = #partner{artifacts = Artifacts}, L) ->
    Skills = partner_artifact:get_artifact_skill(P),
    SkillsScore = skill_lib:skill_power(Skills),
    ArtifactsScore = lists:sum([stronger_data:get_artifact_skill(Enchant)||#item{enchant = Enchant}<- Artifacts]),
    Score = util:ceil(SkillsScore * stronger_data:get_constant(artifact_skill) * 0.001) + ArtifactsScore,
    do_calc_score(Other, Role, P, [{?partner_score_7, Score} | L]);
do_calc_score(_, _Role, _P, L) ->
    L.

partner_base_power(Attr) ->
    lists:sum([stronger_data:get_attr_score(Atom) * Val || {Atom, Val}<- Attr]).