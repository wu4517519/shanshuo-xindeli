%%----------------------------------------------------
% 排行榜日志
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(log_rank).
-export([
    save/1
    ,save/2
    ,do_save/3
    ,rank_name/1
]).
-include("common.hrl").
-include("rank.hrl").
-include("log.hrl").
-include("guild.hrl").
-include("arena.hrl").
-include("sky_ladder.hrl").
-include("arena_cluster.hrl").
-include("home.hrl").
-include("holiday_term_begins.hrl").

%% 排行榜名称
rank_name(?rank_role_lev) -> ?LS("等级");
rank_name(?rank_guild) -> <<"联盟"/utf8>>;
rank_name(?rank_arena) -> ?LS("竞技场");
rank_name(?rank_role_power) -> ?LS("战力");
rank_name(?rank_partner_power) -> ?LS("英雄战力");
rank_name(?rank_dungeon) -> ?LS("副本进度");
rank_name(?rank_star_tower) -> ?LS("星命塔");
rank_name(?rank_feat_point) -> ?LS("成就点");
rank_name(?rank_days_dungeon) -> ?LS("七天剧情");
rank_name(?rank_days_star_tower) -> ?LS("七天星命塔");
rank_name(?rank_days_arena) -> ?LS("七天竞技场");
rank_name(?rank_days_role_power) -> ?LS("七天角色战力");
rank_name(?rank_days_star) -> ?LS("七天命格");
rank_name(?rank_days_partner) -> ?LS("七天英雄");
rank_name(?rank_days_adventure) -> ?LS("七天神界");
rank_name(?rank_endless_round) -> ?LS("无尽试炼");
rank_name(?rank_gemstone) -> ?LS("宝石榜");
rank_name(?rank_recruit) -> ?LS("召唤榜");
rank_name(?rank_loss_gold) -> ?LS("蓝钻消耗榜");
rank_name(?rank_divination) -> ?LS("观星榜");
rank_name(?rank_gemstone_power) -> ?LS("宝石战力榜");
rank_name(?rank_days_gemstone_power) -> ?LS("七天宝石战力榜");
rank_name(?rank_days_hallows) -> ?LS("七天圣器");
rank_name(?rank_days_endless_round) -> ?LS("七天无尽试炼");
rank_name(?rank_days_treasure) -> ?LS("七天寻宝次数");
rank_name(?rank_cross_role_power) -> ?LS("跨服战力");
%%rank_name(?rank_cross_star) ->  ?LS("跨服星命");
%%rank_name(?rank_cross_endless) -> ?LS("跨服七天无尽");
%%rank_name(?rank_cross_hallows) -> ?LS("跨服圣器");
%%rank_name(?rank_days_cross_gemstone) -> ?LS("跨服七日宝石总等级");
%%rank_name(?rank_days_cross_recruit) -> ?LS("跨服七日召唤榜");
%%rank_name(?rank_days_cross_loss_gold) -> ?LS("跨服七日蓝钻消耗榜");
rank_name(?rank_days_cross_hallows) -> ?LS("跨服七日圣器榜");
rank_name(?rank_days_cross_role_power) -> ?LS("跨服七日战力榜");
rank_name(?rank_holiday_coin_rank) -> ?LS("点金排行榜");
rank_name(?rank_holiday_expedition_rank) -> ?LS("远征排行榜");
rank_name(?rank_holiday_shipping_rank) -> ?LS("远航排行榜");
rank_name(?rank_holiday_boss) -> ?LS("活动boss排行榜");
rank_name(?rank_holiday_fast_combat_rank) -> ?LS("快速作战排行榜");
rank_name(?rank_sky_ladder) -> ?LS("跨服天梯");
rank_name(?rank_element_temple) -> ?LS("元素神殿");
rank_name(?rank_holiday_adventure_rank) -> ?LS("冒险活动排行榜");
rank_name(?rank_dungeon_heaven) -> ?LS("神装副本排行榜");
rank_name(?rank_arena_cluster) -> ?LS("跨服竞技场");
rank_name(?rank_home) -> ?LS("家园人气榜");
rank_name(?rank_begin_terms_boss) -> ?LS("开学季副本榜");
rank_name(?rank_secret_dun) -> ?LS("位面谜踪排行榜");
rank_name(?rank_hd_valentines) -> ?LS("情人节活动积分排行榜");
rank_name(?rank_endless_water_round) -> ?LS("无尽试炼水类型");
rank_name(?rank_endless_fire_round) -> ?LS("无尽试炼火类型");
rank_name(?rank_endless_wind_round) -> ?LS("无尽试炼风类型");
rank_name(?rank_endless_light_dark_round) -> ?LS("无尽试炼光暗类型");
rank_name(_) -> <<"未知"/utf8>>.

save(#rank{type = Type, list = List}) ->
    save(List, Type);
save(?rank_arena) ->
    save(arena_lib:list_rank(100), ?rank_arena);
save(?rank_sky_ladder) ->
    save(sky_ladder_lib:list_rank(1000), ?rank_sky_ladder);
save(?rank_arena_cluster) ->
    save(arena_cluster_lib:list_rank(1000), ?rank_arena_cluster);
save(?rank_begin_terms_boss) ->
    save(holiday_term_begins_boss:list_rank(1000), ?rank_begin_terms_boss);
save(Type) when is_integer(Type) ->
    save(rank_mgr:lookup(Type));
save(_) -> ok.
save(L, Type) when is_list(L) ->
    case catch do_save(L, 1, Type) of
        ok -> ?INFO("log_rank, type=~w len:~w", [Type, length(L)]);
        Err -> ?ERR("save_rank==~w type=~w", [Err, Type])
    end;
save(_, _Type) ->
    ok.

%% @doc 排行榜日志处理
do_save([], _Idx, _Type) ->
    ok;
do_save([I | T], Idx, Type) ->
    do_save(I, Idx, Type),
    do_save(T, Idx + 1, Type);
do_save(#guild_rank{id = Gid, index = Idx, name = Gname, power = Power, lev = GLev, members_num = Num, create_time = Time, leader_name = LeaderName}, _Idx, _Type) ->
    log:save(rank, {?rank_guild, Idx, Gid, Gname, Power, util:fbin("glev:~w,num:~w,time:~w,leader:~ts", [GLev, Num, Time, LeaderName])});
do_save(#rank_rc{idx = Rank, id = Id, name = Name, val1 = Val1, val2 = Val2, val3 = Val3, lev = Lev}, Idx, Type) ->
    Rank1 = util:if_true(Rank =:= 0, Idx, Rank),
    log:save(rank, {Type, Rank1, Id, Name, Val1, util:fbin("lev:~w,val2:~w,val3:~w", [Lev, Val2, Val3])});
do_save(#arena_role{id = Id, name = Name, score = Score, lev = Lev}, Idx, Type) ->
    log:save(rank, {Type, Idx, Id, Name, Score, util:fbin("lev:~w", [Lev])});
do_save(#sky_ladder_role{id = {_, <<"robot">>}}, _Idx, _Type) ->
    ok;
do_save(#sky_ladder_role{id = Id, name = Name, rank = Rank, lev = Lev, best_rank = BestRank, power = Power}, Idx, Type) ->
    log:save(rank, {Type, Idx, Id, Name, Rank, util:fbin("power:~w,lev:~w,best_rank:~w", [Power, Lev, BestRank])});
do_save(#arena_cluster_role{id = {_, <<"">>}}, _Idx, _Type) ->
    ok;
do_save(#arena_cluster_role{id = Id, name = Name, rank = Rank, score = Score, lev = Lev, power = Power}, Idx, Type) ->
    log:save(rank, {Type, Idx, Id, Name, Score, util:fbin("power:~w,lev:~w,rank:~w", [Power, Lev, Rank])});
do_save(#home_rank_rc{id = Id, name = Name, rank = Rank, score = Score, worship_num = Worship, visit_num = VisitNum}, _Idx, Type) ->
    log:save(rank, {Type, Rank, Id, Name, Score, util:fbin("score:~w, worship:~w, visit:~w", [Score, Worship, VisitNum])});
do_save(#holiday_term_begins_boss_rank_role{r_id = Id, name = Name, rank = Rank, all_dps = AllDps}, _Idx, Type) ->
    log:save(rank, {Type, Rank, Id, Name, AllDps, util:fbin("dps:~w", [AllDps])});
do_save(_R, _Idx, _Type) ->
    ?ERR("idx:~w type=:~w, r=~w", [_Idx, _Type, _R]),
    ok.
