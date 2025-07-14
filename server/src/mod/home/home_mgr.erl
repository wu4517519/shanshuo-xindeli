%%----------------------------------------------------
%% 家园管理
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(home_mgr).
-behaviour(gen_server).
-export([update_ets/2, roleid_rank/1]).
-export([apply/1, sync_role/3, sync_rand_visit/1, check_put_furniture/7, tab/1, info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {next_rank = 1}).
-include("common.hrl").
-include("role.hrl").
-include("home.hrl").
-include("cluster_dynamic_group.hrl").
-include("var.hrl").
-include("rank.hrl").

%% @doc 同步信息角色
sync_role(Role = #role{id = RoleId}, Ext, Flag) ->
    case ets:member(tab(RoleId), RoleId) of
        true -> sync_role_(Role, Ext, Flag);
        _ -> skip
    end,
    ok.
sync_role_(#role{id = RoleId}, Name, name) ->
    L = [{#home.name, Name}],
    ets:update_element(tab(RoleId), RoleId, L);
sync_role_(#role{id = RoleId}, MainFloor, main_floor) ->
    L = [{#home.main_floor, MainFloor}],
    ets:update_element(tab(RoleId), RoleId, L);
sync_role_(#role{id = RoleId, m_home = #m_home{look_id = LookId}}, _Ext, _Flag) ->
    L = [{#home.look_id, LookId}],
    ets:update_element(tab(RoleId), RoleId, L).

%% @doc 同步信息角色
sync_rand_visit(RandVisit) ->
    d_ets_lib:save_d_ets(home_rand_visit_bak, RandVisit),
    cluster_dynamic_group:cast_main(?cluster_group_type_normal, d_ets_lib, save_d_ets, [home_rand_visit, RandVisit]),
    ok.

%% @doc 保存家园数据到
update_ets(Home = #home{id = RoleId}, all) ->
    d_ets_lib:save_d_ets(tab(RoleId), Home);
update_ets(Home = #home{id = RoleId}, _) ->
    d_ets_lib:save_ets(tab(RoleId), Home);
update_ets(HomeExt = #home_ext{}, all) ->
    d_ets_lib:save_d_ets(home_ext, HomeExt);
update_ets(HomeExt = #home_ext{}, _) ->
    d_ets_lib:save_ets(home_ext, HomeExt).

%% @doc 角色家园对应表
tab({Rid, _}) -> tab(Rid);
tab(1) -> home_1;
tab(2) -> home_2;
tab(3) -> home_3;
tab(4) -> home_4;
tab(5) -> home_5;
tab(N) when is_integer(N) andalso N > 0 -> tab(N rem 5 + 1);
tab(_) -> home_1.

%% @doc 同步操作处理
apply({M, F, A}) ->
    info({apply, M, F, A}).

%% @doc IFNO信息请求
info(Info) -> ?MODULE ! Info.

%% @doc CAST信息请求
cast(Info) -> gen_server:cast(?MODULE, Info).

%% @doc CALL同步调用
call(Info) ->
    ?CALL(?MODULE, Info).

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

init([]) ->
    ?INFO("[~w] 正在启动...", [?MODULE]),
    process_flag(trap_exit, true),
    d_ets_lib:new_d_ets(home_1, "dets/home_1.dets", #home.id, set),
    d_ets_lib:new_d_ets(home_2, "dets/home_2.dets", #home.id, set),
    d_ets_lib:new_d_ets(home_3, "dets/home_3.dets", #home.id, set),
    d_ets_lib:new_d_ets(home_4, "dets/home_4.dets", #home.id, set),
    d_ets_lib:new_d_ets(home_5, "dets/home_5.dets", #home.id, set),
    d_ets_lib:new_ets(home_tile_l_wall, 1, set),
    d_ets_lib:new_ets(home_tile_r_wall, 1, set),
    d_ets_lib:new_ets(home_tile_land, 1, set),

    %% 随机访问
    d_ets_lib:new_d_ets(home_rand_visit, "dets/home_rand_visit.dets", #home_rand_visit.id, set),
    d_ets_lib:load_dets_to_ets(home_rand_visit, fun(D)-> rand_visit_ver(D) end),

    d_ets_lib:new_d_ets(home_rand_visit_bak, "dets/home_rand_visit_bak.dets", #home_rand_visit.id, set),
    d_ets_lib:load_dets_to_ets(home_rand_visit_bak, fun(D)-> rand_visit_ver(D) end),

    %% 人气排行榜
    d_ets_lib:new_d_ets(home_rank, "dets/home_rank.dets", #home_rank_rc.rank, set),
    d_ets_lib:load_dets_to_ets(home_rank, fun(D)-> do_rank_ver(D) end),

    util:set_timer(update_rank_timer, util:rand(300, 540), update_save),

    ets:new(home_role_rank, [set, named_table, public, {keypos, #home_role_rank.id}]),
    ets:new(home_rank_update, [set, named_table, public, {keypos, 1}]),

    Fun = fun(#home_rank_rc{id = RoleId, rank = Rank}, Rank1) ->
        case Rank > 0 of
            true -> ets:insert(home_role_rank, #home_role_rank{rank = Rank, id = RoleId});
            _ -> skip
        end,
        max(Rank, Rank1)
    end,
    NextRank = ets:foldl(Fun, 0, home_rank) + 1,

    %% 额外数据
    d_ets_lib:new_d_ets(home_ext, "dets/home_ext.dets", #home_ext.id, set),

    home_table:init(),
    State = #state{next_rank = NextRank},

    util:set_timer(clear_timer, date:week_next_diff([1], {0, 0, 0}), clear_rank),
    init_merge(),
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(Request, From, State) ->
    case catch do_handle_call(Request, From, State) of
        {reply, Reply, NewState} ->
            {reply, Reply, NewState};
        _Reason ->
            ?ERR("消息处理错误, 消息:~w, ~w", [Request, _Reason]),
            {reply, {false, ?T("执行出错")}, State}
    end.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(Info, State) ->
    case catch do_handle_info(Info, State) of
        {noreply, NewState} ->
            {noreply, NewState};
        _Reason ->
            ?ERR("消息处理错误, 消息:~w, ~w", [Info, _Reason]),
            {noreply, State}
    end.

terminate(_Reason, _State) ->
    d_ets_lib:save(home_1),
    d_ets_lib:save(home_2),
    d_ets_lib:save(home_3),
    d_ets_lib:save(home_4),
    d_ets_lib:save(home_5),
    d_ets_lib:save(home_ext),
    d_ets_lib:save(home_rand_visit),
    d_ets_lib:save(home_rand_visit_bak),
    d_ets_lib:save(home_rank),
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% 执行同步方法
do_handle_call({apply, M, F, A}, _From, State) ->
    case util:exec_fun(M, F, [State | A]) of
        {ok, Reply, NewState} ->
            {reply, Reply, NewState};
        _Reason ->
            ?ERR("执行方法~w时，返回错误的格式~w", [{M, F}, _Reason]),
            {reply, {false, ?T("执行错误")}, State}
    end;

%% 获取随机玩家信息
do_handle_call(get_rand_visit, _From, State) ->
    TabName = case  sys_env:get(home_merge_status, false) of
                  true ->  home_rand_visit_bak;  %% 合服的话直接从备份里拿数据
                  _ ->home_rand_visit
              end,
    NewMatchList =
        case util:get(TabName, '$end_of_table') of
            Continuation when is_tuple(Continuation) ->
                case ets:match(Continuation) of
                    {MatchList, NewContinuation} ->
                        NewMatchListT = [Match || [Match] <- MatchList],
                        put(TabName, NewContinuation),
                        NewMatchListT;
                    _ ->
                        case ets:match(TabName, '$1', 10) of
                            {MatchList, NewContinuation} ->
                                NewMatchListT = [Match || [Match] <- MatchList],
                                put(TabName, NewContinuation),
                                NewMatchListT;
                            _ ->
                                put(TabName, '$end_of_table'),
                                []
                        end
                end;
            _ ->
                case ets:match(TabName, '$1', 10) of
                    {MatchList, NewContinuation} ->
                        NewMatchListT = [Match || [Match] <- MatchList],
                        put(TabName, NewContinuation),
                        NewMatchListT;
                    _ ->
                        put(TabName, '$end_of_table'),
                        []
                end
        end,
    {reply, {ok, NewMatchList}, State};

do_handle_call(_Request, _From, State) ->
    {reply, ok, State}.


%% 执行异步方法
do_handle_info({apply, M, F, A}, State) ->
    case util:exec_fun(M, F, [State | A]) of
        {ok, NewState} ->
            {noreply, NewState};
        _Reason ->
            ?ERR("执行方法~w时，返回错误的格式~w", [{M, F}, _Reason]),
            {noreply, State}
    end;

%% 探访记录
do_handle_info({visit, TarRoleId, IsFriend, Face, FaceFile, FaceUpdateTime, Lev, HomeVisitor = #home_visitor{id = VRoleId, name = VName}, MySoft}, State) ->
    case home_lib:lookup_ext(TarRoleId) of
        {ok, HomeExt = #home_ext{visitors = Visitors, log = Logs}} ->
            Visitors1 = lists:keydelete(VRoleId, #home_visitor.id, Visitors),
            NewVisitors = lists:sublist([HomeVisitor | Visitors1], home_data:get_const(visitors_num_limit)),
            Log = #home_log{type = ?home_log_visit, id = VRoleId, name = VName, face = Face, face_update_time = FaceUpdateTime, face_file = FaceFile, lev = Lev, time = date:unixtime(), is_friend = IsFriend, int_args = [{1, MySoft}]},
            NewLogs = lists:sublist([Log | Logs], 20),
            NewHomeExt = HomeExt#home_ext{visitors = NewVisitors, log = NewLogs},
            home_mgr:update_ets(NewHomeExt, ets),
            var:acc_role_var(TarRoleId, other, ?var_role_var_home_visit, 0),
            {noreply, State};
        _ ->
            {noreply, State}
    end;

do_handle_info({del_visit, TarRoleId, LeaveRoleId}, State) ->
    case home_lib:lookup_ext(TarRoleId) of
        {ok, HomeExt = #home_ext{visitors = Visitors}} ->
            NewVisitors = lists:keydelete(LeaveRoleId, #home_visitor.id, Visitors),
            NewHomeExt = HomeExt#home_ext{visitors = NewVisitors},
            home_mgr:update_ets(NewHomeExt, ets),
            {noreply, State};
        _ ->
            {noreply, State}
    end;

%% 定时保存处理
do_handle_info(update_save, State) ->
    ?DEBUG("家园数据保存:~w", [ets:info(home_rank_update, size)]),
    catch do_save_update(ets:tab2list(home_rank_update)),
    ets:delete_all_objects(home_rank_update),
    util:set_timer(update_rank_timer, util:rand(300, 540), update_save),
    {noreply, State};

do_handle_info(clear_data, State) ->
    erase(home_rand_visit),
    erase(home_rand_visit_bak),
    sys_env:save(home_merge_status, false),
    d_ets_lib:clear_d_ets(home_rand_visit),
    {noreply, State};

%% 跨服重新分布的时候，上传随机访问数据到主服
do_handle_info(re_sync_rand_to_main_zone, State) ->
    ?INFO("开始同步随机访问数据到主服"),
    L = ets:tab2list(home_rand_visit_bak),
    put(home_rand_visit_to_main_zone, L),
    erlang:send_after(util:rand(1, 180), self(), sync_rand_to_main_zone),
    {noreply, State};

%% 上传玩家机器人数据
do_handle_info(sync_rand_to_main_zone, State) ->
    case get(home_rand_visit_to_main_zone) of
        [RandVisit = #home_rand_visit{} | L] ->
            cluster_dynamic_group:cast_main(?cluster_group_type_normal, d_ets_lib, save_d_ets, [home_rand_visit, RandVisit]),
            put(home_rand_visit_to_main_zone, L),
            erlang:send_after(util:rand(100, 280), self(), sync_rand_to_main_zone);
        _ ->
            ok
    end,
    {noreply, State};

%% 人气榜操作
do_handle_info({update_rank, RoleId, Flag}, State = #state{next_rank = NextRank}) ->
    NewNextRank = update_rank(RoleId, Flag, NextRank),
    {noreply, State#state{next_rank = NewNextRank}};

%% 清除排行榜操作
do_handle_info(clear_rank, State) ->
    ?INFO("家园排行清除"),
    List = home:get_rank_list(1, 200, []),
    d_ets_lib:clear_d_ets(home_rank),
    ets:delete_all_objects(home_role_rank),
    ets:delete_all_objects(home_rank_update),
    log_rank:save(#rank{type = ?rank_home, list = List}),
    util:set_timer(clear_timer, date:week_next_diff([1], {0, 0, 0}), clear_rank),
    {noreply, State#state{next_rank = 1}};

do_handle_info(_Info, State) ->
    {noreply, State}.

%% 检查是否可放置家具,角色进程调用保存
-spec check_put_furniture(tuple(), bitstring(), pos_integer(), pos_integer(), pos_integer(), list(), pos_integer()) -> ok | {false, bitstring()}.
check_put_furniture(RoleId, RoleName, WallBid, LandBid, NewSoft, List, 1) ->
    case check_type(WallBid, LandBid) of
        {false, Msg} ->
            {false, Msg};
        _ ->
            case home_lib:lookup(RoleId) of
                {ok, Home} ->
                    case check_tile(List, #{}, #{}, 0) of
                        true ->
                            NewHomeUnit = [#home_unit{bid = Bid, index = Index, dir = Dir} || {Bid, Index, Dir} <- List],
                            NewHome = Home#home{wall_bid = WallBid, land_bid = LandBid, soft = NewSoft, home_unit = NewHomeUnit, bid = RoleName},
                            home_mgr:update_ets(NewHome, all),
                            ok;
                        {false, Msg} ->
                            {false, Msg}
                    end;
                _ ->
                   {false, ?T("家园不存在")}
            end
    end;
check_put_furniture(RoleId, RoleName, WallBid, LandBid, NewSoft, List, Floor) ->
    case check_type(WallBid, LandBid) of
        {false, Msg} ->
            {false, Msg};
        _ ->
            case home_lib:lookup(RoleId) of
                {ok, Home = #home{floor_list = FloorList}} ->
                    case check_tile(List, #{}, #{}, 0) of
                        true ->
                            case lists:keyfind(Floor, #home_floor.floor, FloorList) of
                                #home_floor{} ->
                                    NewHomeUnit = [#home_unit{bid = Bid, index = Index, dir = Dir} || {Bid, Index, Dir} <- List],
                                    NewHomeFloor = #home_floor{floor = Floor, wall_bid = WallBid, land_bid = LandBid, soft = NewSoft, home_unit = NewHomeUnit},
                                    NewFloorList = lists:keystore(Floor, #home_floor.floor, FloorList, NewHomeFloor),
                                    NewHome = Home#home{bid = RoleName, floor_list = NewFloorList},
                                    home_mgr:update_ets(NewHome, all),
                                    ok;
                                _ ->
                                    {false, ?T("该楼层尚未开通")}
                            end;
                        {false, Msg} ->
                            {false, Msg}
                    end;
                _ ->
                    {false, ?T("家园不存在")}
            end
    end.

check_type(WallBid, LandBid) ->
    WallType = home_data:get_type(WallBid),
    LandType = home_data:get_type(LandBid),
    if
        WallType =/= ?home_unit_type_wall_all -> {false, ?T("该家具不是墙壁")};
        LandType =/= ?home_unit_type_land_all -> {false, ?T("该家具不是地板")};
        true -> true
    end.

%% 检查格子
check_tile([], _LockMap, _LockMap2, LockTile) ->
    LimitTile = home_data:get_const(floor_effective_area_limit),
    if
        LockTile > LimitTile -> {false, ?T("家具占用格子过多")};
        true -> true
    end;
check_tile([{Bid, Index, Dir} | Other], LockMap, LockMap2, LockTile) ->
    case home_data:get(Bid) of
        #home_unit_data{type = ?home_unit_type_land, tile_list_1 = TileList1, tile_list_2 = TileList2} ->
            TileList = util:if_true(Dir == 1, TileList1, TileList2),
            case home_table:lock_tile(?home_tile_type_land, Index, TileList, LockMap) of
                NewLockMap when is_map(NewLockMap) ->
                    AddTile = length(TileList),
                    NewLockTile = LockTile + AddTile,
                    check_tile(Other, NewLockMap, LockMap2, NewLockTile);
                _ ->
                    {false, ?T("该位置已被占用")}
            end;
        #home_unit_data{type = ?home_unit_type_wall, tile_list_1 = TileList1, tile_list_2 = TileList2} ->
            TileType = util:if_true(Dir == 1, ?home_tile_type_l_wall, ?home_tile_type_r_wall),
            TileList = util:if_true(Dir == 1, TileList1, TileList2),
            case home_table:lock_tile(TileType, Index, TileList, LockMap) of
                NewLockMap when is_map(NewLockMap) ->
                    check_tile(Other, NewLockMap, LockMap2, LockTile);
                _ ->
                    {false, ?T("该位置已被占用")}
            end;
        #home_unit_data{type = ?home_unit_type_carpet, tile_list_1 = TileList1, tile_list_2 = TileList2} ->
            TileList = util:if_true(Dir == 1, TileList1, TileList2),
            case home_table:lock_tile(?home_tile_type_land, Index, TileList, LockMap2) of
                NewLockMap when is_map(NewLockMap) ->
                    check_tile(Other, LockMap, NewLockMap, LockTile);
                _ ->
                    {false, ?T("该位置已被占用")}
            end;
        _ ->
            {false, ?T("该物品不是家具")}
    end.

%% @doc 更新家园人气排名
update_rank(RoleId, Flag, NextRank) ->
    Now = date:unixtime(),
    case roleid_rank(RoleId) of
        Rc = #home_rank_rc{worship_num = WorshipNum, visit_num = VisitNum} ->
            {NewWorshipNum, NewVisitNum, NewScore} = calc_score(WorshipNum, VisitNum, Flag),
            NewRc = Rc#home_rank_rc{worship_num = NewWorshipNum, visit_num = NewVisitNum, score = NewScore, time = Now},
            do_update_rank(NewRc),
            NextRank;
        false ->
            case role_robot:get_role(RoleId) of
                {ok, #role_robot{face_id = FaceId, face_update_time = FaceTime, face_file = FaceFile, lev = Lev, name = Name, avatar_bid = AvatarBid, is_open_home = ?true, soft = Soft}} ->
                    {NewWorshipNum, NewVisitNum, NewScore} = calc_score(0, 0, Flag),
                    NewRc = #home_rank_rc{rank = NextRank, id = RoleId, worship_num = NewWorshipNum, visit_num = NewVisitNum, score = NewScore, face = FaceId, face_update_time = FaceTime, face_file = FaceFile, lev = Lev, name = Name, avatar_bid = AvatarBid, soft = Soft, time = Now},
                    do_update_rank(NewRc),
                    NextRank + 1;
                _ ->
                    NextRank
            end
    end.

do_update_rank(#home_rank_rc{name = Name, rank = Rank}) when Rank =< 0->
    ?ERR("~ts的家园排行居然突破了0 ~w", [Name, Rank]),
    skip;
do_update_rank(HomeRankRc = #home_rank_rc{rank = 1, id = RoleId}) ->
    ets:insert(home_rank, HomeRankRc),
    ets:insert(home_role_rank, #home_role_rank{id = RoleId, rank = 1}),
    ets:insert(home_rank_update, {1}),
    ok;
do_update_rank(HomeRankRc = #home_rank_rc{rank = Rank, id = RoleId, score = Score}) -> %% 加分 排名向上尝试
    case ets:lookup(home_rank, Rank - 1) of
        [OldRc = #home_rank_rc{id = RoleId2, score = Score2}] when Score > Score2 ->
            ets:insert(home_rank, OldRc#home_rank_rc{rank = Rank}),
            ets:update_element(home_role_rank, RoleId2, {#home_role_rank.rank, Rank}),
            ets:insert(home_rank_update, {Rank}),
            do_update_rank(HomeRankRc#home_rank_rc{rank = Rank - 1});
        _ ->
            ets:insert(home_rank, HomeRankRc),
            ets:insert(home_role_rank, #home_role_rank{id = RoleId, rank = Rank}),
            ets:insert(home_rank_update, {Rank}),
            ok
    end.

%% 计算分数
calc_score(WorshipNum, VisitNum, worship) ->
    {WorshipRate, VisitRate} = home_data:get_const(popularity_formula),
    NewScore = (WorshipNum + 1) * WorshipRate + VisitNum * VisitRate,
    NewWorshipNum = WorshipNum + 1,
    {NewWorshipNum, VisitNum, NewScore};
calc_score(WorshipNum, VisitNum, _) ->
    {WorshipRate, VisitRate} = home_data:get_const(popularity_formula),
    NewScore = WorshipNum * WorshipRate + (VisitNum + 1) * VisitRate,
    NewVisitNum = VisitNum + 1,
    {WorshipNum, NewVisitNum, NewScore}.

rand_visit_ver({home_rand_visit, RoleId, Name, Lev, Sex, Face, Power, LastLogin}) ->
    Soft = home_lib:get_soft(RoleId),
    rand_visit_ver({home_rand_visit, RoleId, Name, Lev, Sex, Face, Power, LastLogin, Soft});
rand_visit_ver({home_rand_visit, RoleId, Name, Lev, Sex, Face, Power, LastLogin, Soft}) ->
    FaceUpdateTime = 0,
    FaceFile = <<>>,
    rand_visit_ver({home_rand_visit, RoleId, Name, Lev, Sex, Face, Power, LastLogin, Soft, FaceUpdateTime, FaceFile});
rand_visit_ver(D) ->
    {ok, D}.

do_rank_ver({home_rank_rc, RoleId, Name, Lev, Face, AvatarBid, Time, CacheTime, WorShipNum, VisitNum, Soft, Score, Rank}) ->
    FaceUpdateTime = 0,
    FaceFile = <<>>,
    do_rank_ver({home_rank_rc, RoleId, Name, Lev, Face, AvatarBid, Time, CacheTime, WorShipNum, VisitNum, Soft, Score, Rank, FaceUpdateTime, FaceFile});
do_rank_ver(D) ->
    {ok, D}.

%% 获取角色ID的排名
-spec roleid_rank(tuple()) -> #home_rank_rc{} | false.
roleid_rank(RoleId) ->
    case ets:lookup(home_role_rank, RoleId) of
        [#home_role_rank{rank = Rank}] -> get_rank_rc(Rank);
        _ -> false
    end.

get_rank_rc(Rank) ->
    case ets:lookup(home_rank, Rank) of
        [Rc = #home_rank_rc{}] -> Rc;
        _ -> false
    end.

%% 保存变化数据
do_save_update([]) -> skip;
do_save_update([{Rank} | T]) ->
    case get_rank_rc(Rank) of
        RankRc = #home_rank_rc{} ->
            dets:insert(home_rank, RankRc);
        _ -> skip
    end,
    do_save_update(T).

%% 初始化合服状态
init_merge() ->
    MergeIndex = sys_env:get(merge_index, 0),
    NowIndex = sys_env:get(home_merge_index, 0),
    case MergeIndex =/= NowIndex of
        true -> %% 进行了合服操作，随机访问列表用本地的
            sys_env:save(home_merge_index, MergeIndex),
            sys_env:save(home_merge_status, true),
            ok;
        _ ->
            skip
    end,
    ok.