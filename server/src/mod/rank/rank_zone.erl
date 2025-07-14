%%----------------------------------------------------
%  排行榜分区进程
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(rank_zone).
-behaviour(gen_server).
-export([
    cfg/1
    ,local_type_group_type/1
    ,group_type_local_type/1
    ,update_ets/1
    ,update_rank/3
    ,first_sort_key/1
    ,in_cross_rank/4
]).
-export([info/2, cast/2, call/2, start/1]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {zone, type, type_list = []}).
-include("common.hrl").
-include("rank.hrl").
-include("cluster.hrl").
-include("cluster_dynamic_group.hrl").
-include_lib("stdlib/include/ms_transform.hrl").

-define(zone_type_zone, 0).
-define(zone_type_center, 1).
-define(zone_type_group, 2).

-define(r_key(Type), {rank, Type}).
-define(r_timer(Type), {rank_timer, Type}).
-define(rank_save_time, 5000).     %% 多久保存一次
-define(cross_world_lev, 80).      %% 跨服排行世界等级

%% 本地转转换成小组跨服榜
local_type_group_type(?rank_role_power) -> ?rank_cross_role_power;
local_type_group_type(?rank_guild) -> ?rank_cross_guild;
local_type_group_type(?rank_sky_ladder) -> ?rank_cross_sky_ladder;
%% local_type_group_type(?rank_gemstone) -> ?rank_days_cross_gemstone;
%% local_type_group_type(?rank_endless_round) -> ?rank_cross_endless;
%% local_type_group_type(?rank_recruit) -> ?rank_days_cross_recruit;
%% local_type_group_type(?rank_loss_gold) -> ?rank_days_cross_loss_gold;
%% local_type_group_type(?rank_divination) -> ?rank_days_cross_divination;
local_type_group_type(_) -> 0.

%% 小组跨服榜转本地
group_type_local_type(?rank_cross_role_power) -> ?rank_role_power;
group_type_local_type(?rank_cross_guild) -> ?rank_guild;
group_type_local_type(?rank_cross_sky_ladder) -> ?rank_sky_ladder;
%% group_type_local_type(?rank_days_cross_gemstone) -> ?rank_gemstone;
%% group_type_local_type(?rank_cross_endless) -> ?rank_endless_round;
%% group_type_local_type(?rank_days_cross_recruit) -> ?rank_recruit;
%% group_type_local_type(?rank_days_cross_loss_gold) -> ?rank_loss_gold;
%% group_type_local_type(?rank_days_cross_divination) -> ?rank_divination;
group_type_local_type(_) -> 0.

%% @doc 排行榜配置
-spec cfg(non_neg_integer()) -> #rank_cfg{}.
cfg({Type, _Group}) -> cfg(Type);
%% 排行1区
cfg(Type = ?rank_role_lev) -> #rank_cfg{type = Type, zone = rank_zone_1, keys = [{asc,#rank_rc.val2},#rank_rc.val1], min_val = 10};
cfg(Type = ?rank_dungeon) -> #rank_cfg{type = Type, zone = rank_zone_1, keys = [#rank_rc.val1]};
cfg(Type = ?rank_star_tower) -> #rank_cfg{type = Type, zone = rank_zone_1, keys = [{asc, #rank_rc.val2}, #rank_rc.val1]};
cfg(Type = ?rank_days_treasure) -> #rank_cfg{type = Type, zone = rank_zone_1, keys = [#rank_rc.val1]};
cfg(Type = ?rank_secret_dun) -> #rank_cfg{type = Type, zone = rank_zone_1, keys = [{asc, #rank_rc.val2}, #rank_rc.val1]};
cfg(Type = ?rank_endless_water_round) -> #rank_cfg{type = Type, zone = rank_zone_1, keys = [#rank_rc.val1]};
cfg(Type = ?rank_endless_fire_round) -> #rank_cfg{type = Type, zone = rank_zone_1, keys = [#rank_rc.val1]};
cfg(Type = ?rank_endless_wind_round) -> #rank_cfg{type = Type, zone = rank_zone_1, keys = [#rank_rc.val1]};
cfg(Type = ?rank_endless_light_dark_round) -> #rank_cfg{type = Type, zone = rank_zone_1, keys = [#rank_rc.val1]};

%% 排行2区
cfg(Type = ?rank_days_adventure) -> #rank_cfg{type = Type, zone = rank_zone_2, keys = [#rank_rc.val1], min_val = 5};
cfg(Type = ?rank_endless_round) -> #rank_cfg{type = Type, zone = rank_zone_2, keys = [#rank_rc.val1]};
cfg(Type = ?rank_divination) -> #rank_cfg{type = Type, zone = rank_zone_2, keys = [#rank_rc.val1]};
cfg(Type = ?rank_holiday_coin_rank) -> #rank_cfg{type = Type, zone = rank_zone_2, keys = [{asc, #rank_rc.val2}, #rank_rc.val1]};
cfg(Type = ?rank_holiday_fast_combat_rank) -> #rank_cfg{type = Type, zone = rank_zone_2, keys = [{asc, #rank_rc.val2}, #rank_rc.val1]};
cfg(Type = ?rank_holiday_adventure_rank) -> #rank_cfg{type = Type, zone = rank_zone_2, keys = [#rank_rc.val2, #rank_rc.val1]};
cfg(Type = ?rank_dungeon_heaven) -> #rank_cfg{type = Type, zone = rank_zone_2, keys = [{asc, #rank_rc.val2}, #rank_rc.val1]};

%% 排行3区
cfg(Type = ?rank_gemstone) -> #rank_cfg{type = Type, zone = rank_zone_3, keys = [#rank_rc.val1], min_val = 30 };
cfg(Type = ?rank_recruit) -> #rank_cfg{type = Type, zone = rank_zone_3, keys = [#rank_rc.val1], min_val = 5 };
cfg(Type = ?rank_loss_gold) -> #rank_cfg{type = Type, zone = rank_zone_3, keys = [#rank_rc.val1], min_val = 100 };
cfg(Type = ?rank_holiday_shipping_rank) -> #rank_cfg{type = Type, zone = rank_zone_3, keys = [{asc, #rank_rc.val2}, #rank_rc.val1]};
cfg(Type = ?rank_holiday_expedition_rank) -> #rank_cfg{type = Type, zone = rank_zone_3, keys = [{asc, #rank_rc.val2}, #rank_rc.val1]};
cfg(Type = ?rank_holiday_boss) -> #rank_cfg{type = Type, zone = rank_zone_3, keys = [{asc, #rank_rc.val2}, #rank_rc.val1]};

%% 排行4区
cfg(Type = ?rank_role_power) -> #rank_cfg{type = Type, zone = rank_zone_4, keys = [#rank_rc.val2,#rank_rc.val1], min_val = 1000};
cfg(Type = ?rank_feat_point) -> #rank_cfg{type = Type, zone = rank_zone_4, keys = [#rank_rc.val1], min_val = 1};
cfg(Type = ?rank_days_partner) -> #rank_cfg{type = Type, zone = rank_zone_4, keys = [#rank_rc.val3, #rank_rc.val2,#rank_rc.val1] };
cfg(Type = ?rank_gemstone_power) -> #rank_cfg{type = Type, zone = rank_zone_4, keys = [#rank_rc.val1] };
cfg(Type = ?rank_element_temple) -> #rank_cfg{type = Type, zone = rank_zone_4, keys = [#rank_rc.val1] };
cfg(Type = ?rank_hd_valentines) -> #rank_cfg{type = Type, zone = rank_zone_4, keys = [{asc, #rank_rc.val2}, #rank_rc.val1]};

%% 小组跨服榜
cfg(Type = ?rank_cross_guild) -> #rank_cfg{type = Type, zone = rank_zone_1001, keys = [#rank_rc.val2, #rank_rc.val1, #rank_rc.lev]};
%% cfg(Type = ?rank_cross_star) -> #rank_cfg{type = Type, zone = rank_zone_1002, keys = [#rank_rc.val1]};
%% cfg(Type = ?rank_cross_endless) -> #rank_cfg{type = Type, zone = rank_zone_1002, keys = [#rank_rc.val1], min_val = 20};
%% cfg(Type = ?rank_days_cross_divination) -> #rank_cfg{type = Type, zone = rank_zone_1002, keys = [#rank_rc.val1]};
%% 
%% cfg(Type = ?rank_cross_hallows) -> #rank_cfg{type = Type, zone = rank_zone_1003, keys = [#rank_rc.val1] };
%% cfg(Type = ?rank_days_cross_gemstone) -> #rank_cfg{type = Type, zone = rank_zone_1003, keys = [#rank_rc.val1] };
%% cfg(Type = ?rank_days_cross_recruit) -> #rank_cfg{type = Type, zone = rank_zone_1003, keys = [#rank_rc.val1] };
%% cfg(Type = ?rank_days_cross_loss_gold) -> #rank_cfg{type = Type, zone = rank_zone_1003, keys = [#rank_rc.val1] };

cfg(Type = ?rank_cross_role_power) -> #rank_cfg{type = Type, zone = rank_zone_1004, keys = [#rank_rc.val2,#rank_rc.val1], min_val = 1000};
cfg(Type) when Type > 1000 -> #rank_cfg{type = Type, zone = rank_zone_1005};

%% 排行5区
cfg(Type) -> #rank_cfg{type = Type}.

%% 更新ets表
-spec update_ets(#rank{}) -> ok.
update_ets(Rank = #rank{type = Type, list = L}) ->
    {Len, NewL} = update_idx(L, 1, []),
    NRank = Rank#rank{len = Len, list = NewL, ctime = date:unixtime()},
    ets:insert(sys_rank, NRank),
    put(?r_key(Type), NRank).

%% 获取第一排行键
first_sort_key(SortKeys) ->
    case lists:reverse(SortKeys) of
        [{_, Key} | _] -> Key;
        [Key | _] -> Key
    end.

%% @doc 数据排行
-spec update_rank(Max::pos_integer(), [pos_integer()], [tuple()]) -> {[tuple()], non_neg_integer()}.
update_rank(Max, SortKeys, ToSortList) ->
    SortList = util:keys_sort(SortKeys, ToSortList), %% 倒序让条件相同情况下 先上榜在前
    Len = length(SortList),
    if
        Max =:= 0 orelse Len < Max -> %% 排行榜未满，直接上榜
            {SortList, 0};
        Len =:= Max -> %% 排行榜刚刚满数
            [LastPlayer | _] = lists:reverse(SortList),
            FirstBasis = first_sort_key(SortKeys),
            {SortList, element(FirstBasis,LastPlayer)};
        Len =:= Max + 1 -> %% 排行榜超出指定长度，需去除最后一名
            [_N | AscendRankedData] = lists:reverse(SortList),
            [LastPlayer | _] = AscendRankedData,
            FirstBasis = first_sort_key(SortKeys),
            {lists:reverse(AscendRankedData), element(FirstBasis,LastPlayer)};
        true ->
            {lists:sublist(SortList, Max), 0}
    end.

%% @doc 数据排行 增量排行
-spec update_rank_by_add(Max::pos_integer(), [pos_integer()], tuple(), [tuple()]) -> {[tuple()], non_neg_integer()}.
update_rank_by_add(Max, SortKeys, AddE, SortList0) ->
    SortList = list_util:add_sort(SortList0, AddE, lists:reverse(SortKeys), #rank_rc.id), %% 倒序让条件相同情况下 先上榜在前
    Len = length(SortList),
    if
        Max =:= 0 orelse Len < Max -> %% 排行榜未满，直接上榜
            {SortList, 0};
        Len =:= Max -> %% 排行榜刚刚满数
            [LastPlayer | _] = lists:reverse(SortList),
            FirstBasis = first_sort_key(SortKeys),
            {SortList, element(FirstBasis,LastPlayer)};
        Len =:= Max + 1 -> %% 排行榜超出指定长度，需去除最后一名
            [_N | AscendRankedData] = lists:reverse(SortList),
            [LastPlayer | _] = AscendRankedData,
            FirstBasis = first_sort_key(SortKeys),
            {lists:reverse(AscendRankedData), element(FirstBasis,LastPlayer)};
        true ->
            {lists:sublist(SortList, Max), 0}
    end.

%% @doc IFNO信息请求
info(Type, Info) -> element(#rank_cfg.zone, cfg(Type)) ! Info.

%% @doc CAST信息请求
cast(Type, Info) ->
    ?DEBUG("rank zone cast ~w, ~w",[element(#rank_cfg.zone, cfg(Type)), Info]),
    gen_server:cast(element(#rank_cfg.zone, cfg(Type)), Info).

%% @doc CALL同步调用
call(Type, Info) ->
    ?CALL(element(#rank_cfg.zone, cfg(Type)), Info).

start(Zone) ->
    gen_server:start(?MODULE, [Zone], []).

init([Zone]) ->
    ?INFO("[~w] 正在启动...~w", [?MODULE,  Zone]),
    process_flag(trap_exit, true),
    erlang:send_after(600000 + Zone * 20000, self(), loop_gc),
    ZoneType = case sys_env:get(server_type) of 
        center -> ?zone_type_center;
        _ when Zone > 1000 -> ?zone_type_group;
        _ -> ?zone_type_zone 
    end,
    State = #state{zone = Zone, type = ZoneType},
    Atom = list_to_atom(lists:concat(["rank_zone_", Zone])),
    put(zone_atom, Atom),
    erlang:register(Atom, self()),
    %% 如果是中心服，保存要同步到普通服的排行榜类型
    case ZoneType of
        ?zone_type_center ->
            ets:new(ets_name(Zone), [set, named_table, public, {keypos, 1}]),
            erlang:send_after(?minu_ms(1), self(), interval_check);
        ?zone_type_group ->
            ets:new(ets_name(Zone), [set, named_table, public, {keypos, 1}]),
            erlang:send_after(util:rand(60000, 90000), self(), interval_check);
        _ -> ok
    end,
    ?INFO("[~w] 启动完成==>~w", [?MODULE, Zone]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

%% 上榜处理
handle_cast({in_rank, Type, Id, Value, NewData}, State) ->
    ?DEBUG("in rank ~w, ~w,~w",[Type, Id, Value]),
    Rank = #rank{list = RankList, len = Len, last_val = LastValue} = get_cache(Type),
    #rank_cfg{num = Max, keys = SortKeys} = cfg(Type),
    case lists:keyfind(Id, ?rank_rc_key, RankList) of
        false -> %% 当前角色不在榜上 试上榜
            case lists:reverse(SortKeys) of
                [{asc, _} | _] when Value > LastValue andalso Max =< Len -> %% 条件不满足 无法上榜 直接返回
                    {noreply, State};
                _ when Value < LastValue andalso Max =< Len -> %% 条件不满足 无法上榜 直接返回
                    {noreply, State};
                _ ->
                    %% ToSortList = [NewData | lists:reverse(RankList)],
                    %% {NewRankList, NewLastValue} = update_rank(Max, SortKeys, ToSortList),
                    {NewRankList, NewLastValue} = update_rank_by_add(Max, SortKeys, NewData, RankList),
                    NewRank = Rank#rank{list = NewRankList, last_val = NewLastValue},
                    update_cache(NewRank),
                    in_cross_rank(Type, Id, Value, NewData),
                    {noreply, State}
          end;
        _OldData -> %% 当前在榜上 数据有变化 更新榜上数据
            %% NRandList = lists:keyreplace(Id, ?rank_rc_key, RankList, NewData), %% 把榜上数据替换成最新数据
            %% ToSortList = lists:reverse(NRandList), %% 为确保数值一致情况下先上榜排行在前
            %% {NewRankList, NewLastValue} = update_rank(Max, SortKeys, ToSortList),
            {NewRankList, NewLastValue} = update_rank_by_add(Max, SortKeys, NewData, RankList),
            NewRank = Rank#rank{list = NewRankList, last_val = NewLastValue},
            update_cache(NewRank),
            in_cross_rank(Type, Id, Value, NewData),
            {noreply, State}
    end;

%% 更新值操作
handle_cast({repair, Type}, State) ->
    ?INFO("修正操作行:~w", [Type]),
    Rank = #rank{list = RankList} = get_cache(Type),
    NewRankList = repair(RankList, []),
    NewRank = Rank#rank{list = NewRankList},
    update_cache(NewRank),
    {noreply, State};
handle_cast({update_val, Type, Id, KVList}, State) ->
    Rank = #rank{list = RankList} = get_cache(Type),
    case lists:keyfind(Id, ?rank_rc_key, RankList) of
        false -> %% 没有在榜上
            {noreply, State};
        OldData -> %% 在榜上 进行下榜操作
            #rank_cfg{num = Max, keys = SortKeys} = cfg(Type),
            NewData = update_kv(KVList, OldData),
            NRandList = lists:keyreplace(Id, ?rank_rc_key, RankList, NewData), %% 把榜上数据替换成最新数据
            ToSortList = lists:reverse(NRandList), %% 为确保数值一致情况下先上榜排行在前
            {NewRankList, NewLastValue} = update_rank(Max, SortKeys, ToSortList),
            NewRank = Rank#rank{list = NewRankList, last_val = NewLastValue},
            update_cache(NewRank),
            {noreply, State}
    end;

%% 更新值操作
handle_cast({update_val, Type, Id, Pos, Val}, State) ->
    Rank = #rank{list = RankList} = get_cache(Type),
    case lists:keyfind(Id, ?rank_rc_key, RankList) of
        false -> %% 没有在榜上
            {noreply, State};
        OldData -> %% 在榜上 进行下榜操作
            #rank_cfg{num = Max, keys = SortKeys} = cfg(Type),
            NewData = setelement(Pos, OldData, Val),
            NRandList = lists:keyreplace(Id, ?rank_rc_key, RankList, NewData), %% 把榜上数据替换成最新数据
            ToSortList = lists:reverse(NRandList), %% 为确保数值一致情况下先上榜排行在前
            {NewRankList, NewLastValue} = update_rank(Max, SortKeys, ToSortList),
            NewRank = Rank#rank{list = NewRankList, last_val = NewLastValue},
            update_cache(NewRank),
            {noreply, State}
    end;

%% 下榜操作
handle_cast({exit_rank, Type, Id}, State) ->
    Rank = #rank{list = RankList} = get_cache(Type),
    case lists:keyfind(Id, ?rank_rc_key, RankList) of
        false -> %% 没有在榜上
            {noreply, State};
        _ -> %% 在榜上 进行下榜操作
            NewRankList = lists:keydelete(Id, ?rank_rc_key, RankList),
            update_cache(Rank#rank{list = NewRankList, last_val = 0}),
            {noreply, State}
    end;

%% 指定时间内未登录处理踢除处理
handle_cast({nologin, Type, T}, State) ->
    case get_cache(Type) of
        Rank = #rank{list = RankList = [#rank_rc{} | _]} ->
            OutTime = date:unixtime() - T,
            NewRankList = [Rc || Rc = #rank_rc{time = Time} <- RankList, Time >= OutTime],
            update_cache(Rank#rank{list = NewRankList});
        _ ->
            skip
    end,
    {noreply, State};

%% @doc 清空排行榜
handle_cast({clear, Type}, State) ->
    ?INFO("清空排行榜:~w", [Type]),
    Rank = get_cache(Type),
    NewRank = Rank#rank{list = []},
    update_cache(NewRank),
    {noreply, State};

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(loop_gc, State) ->
    sys_gc:gc(self()),
    erlang:send_after(600000, self(), loop_gc),
    {noreply, State};

%% 保存排行榜数据到ets
handle_info({save_to_ets, Type}, State = #state{type = ZoneType, zone = Zone}) ->
    erase(?r_timer(Type)),
    update_ets(get_cache(Type)),
    case ZoneType of
        ?zone_type_center ->
            ets:insert_new(ets_name(Zone), {Type, date:unixtime()});
        ?zone_type_group ->
            ets:insert_new(ets_name(Zone), {Type, date:unixtime()});
        _ -> ok
    end,

    {noreply, State};

handle_info(interval_check, State = #state{type = ?zone_type_center, zone = Zone}) ->
    Now = date:unixtime(),
    %% 每个一段时间刷新到普通服
    IdList = ets:select(ets_name(Zone), ets:fun2ms(fun({Id, Time}) when Now > Time + ?minu_s(3) -> Id end)),

    [begin RankRecord = get_cache(ClusterRankType),
        cluster_lib:cast({plat_group, RankType, PGroup}, rank_mgr, info, [{sync_cluster_rank, [RankType, RankRecord#rank{type = RankType, ctime = Now}]}]) ,
        ets:delete(ets_name(Zone), ClusterRankType)
     end || {RankType, PGroup} = ClusterRankType <- IdList],

    erlang:send_after(?minu_ms(1), self(), interval_check),
    {noreply, State};

handle_info(interval_check, State = #state{type = ?zone_type_group, zone = Zone}) ->
    Now = date:unixtime(),
    %% 每个一段时间刷新到普通服
    IdList = ets:select(ets_name(Zone), ets:fun2ms(fun({Id, Time}) when Now > Time + ?minu_s(1) -> Id end)),

    [begin RankRecord = get_cache(RankType),
        cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, rank_mgr, info, [{sync_cluster_rank, [RankType, RankRecord#rank{type = RankType, ctime = Now}]}]) ,
        ets:delete(ets_name(Zone), RankType)
     end || RankType <- IdList],

    erlang:send_after(?minu_ms(1), self(), interval_check),
    {noreply, State};

handle_info(sync_group_rank, State = #state{type = ?zone_type_zone}) ->
    case sys_env:get(cluster_dynamic_group_mode) of 
        Mode when Mode =:= ?cluster_group_mode_rand orelse Mode =:= ?cluster_group_mode_order ->
            WorldLev = world_lev:get_world_lev(),
            case cluster_dynamic_group:has_main(?cluster_group_type_normal) of 
                false -> %% 未连上主服，等待主服连接
                    ok;
                _ when WorldLev < ?cross_world_lev ->
                    ok;
                _ ->
                    RankTypes = [RankType || RankType <- ?rank_all_types, local_type_group_type(RankType) =/= 0, (cfg(RankType))#rank_cfg.zone =:= get(zone_atom)],
                    ?DEBUG("开始同步排行榜到小组跨服中:~w", [RankTypes]),
                    util:set_ms_timer(sync_group_rank, util:rand(20000, 40000), {sync_group_rank, RankTypes})
            end;
        _ -> pass 
    end,
    {noreply, State};

handle_info({sync_group_rank, [RankType | L]}, State = #state{type = ?zone_type_zone}) ->
    #rank{list = List} = get_cache(RankType),
    [in_cross_rank(RankType, element(?rank_rc_key, D), element(#rank_rc.val1, D), D) || D <- List],
    util:set_timer(sync_group_rank, 10, {sync_group_rank, L}),
    {noreply, State};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ?INFO("关闭排行榜区:~w", [_State#state.zone]),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%%--------------------------------------
%% 内部方法
%%--------------------------------------

%% @doc 更新排名
update_idx([], Idx, L) ->
    {Idx - 1, lists:reverse(L)};
update_idx([R = #rank_rc{} | T], Idx, L) ->
    update_idx(T, Idx + 1, [R#rank_rc{idx = Idx} | L]);
update_idx([I | T], Idx, L) ->
    update_idx(T, Idx + 1, [I | L]).

%% 更新缓存
-spec update_cache(#rank{}) -> ok.
update_cache(Rank = #rank{type = Type, list = L}) ->
    Len = length(L),
    NewRank = Rank#rank{len = Len},
    put(?r_key(Type), NewRank),
    case put(?r_timer(Type), ?true) of
        undefined -> erlang:send_after(?rank_save_time, self(), {save_to_ets, Type});
        _ -> skip
    end.

%% 获取缓存
get_cache(Type) ->
    case get(?r_key(Type)) of
        undefined ->
            Rank = rank_mgr:lookup(Type),
            put(?r_key(Type), Rank),
            Rank;
        Rank ->
            Rank
    end.

ets_name(Zone) ->list_to_atom(lists:concat(["ets_rank_zone_", Zone])).

%% @doc 跨服排行榜处理
in_cross_rank(Type, Id, Value, Data) ->
    case local_type_group_type(Type) of 
        0 -> pass;
        GroupType ->
            #rank_cfg{min_val = MinVal} = cfg(GroupType),
            WorldLev = world_lev:get_world_lev(),
            case sys_env:get(cluster_dynamic_group_mode) of 
                ?cluster_group_mode_rand when MinVal =< Value andalso WorldLev >= ?cross_world_lev ->
                    cluster_dynamic_group:cast_main(?cluster_group_type_normal, rank_zone, cast, [GroupType, {in_rank, GroupType, Id, Value, Data}]);
                ?cluster_group_mode_order when MinVal =< Value andalso WorldLev >= ?cross_world_lev ->
                    cluster_dynamic_group:cast_main(?cluster_group_type_normal, rank_zone, cast, [GroupType, {in_rank, GroupType, Id, Value, Data}]);
                _ -> pass
            end
    end.

update_kv([], Data) ->
    Data;
update_kv([{Pos, Val} | T], Data) ->
    NewData = setelement(Pos, Data, Val),
    update_kv(T, NewData).

repair([], L) ->
    lists:reverse(L);
repair([I = #rank_rc{face_update_time = FaceUpdateTime, face_file = FaceFile} | T], L) when is_integer(FaceFile) andalso is_binary(FaceUpdateTime) ->
    repair(T, [I#rank_rc{face_update_time = FaceFile, face_file = FaceUpdateTime} | L]);
repair([I | T], L) ->
    repair(T, [I | L]).
