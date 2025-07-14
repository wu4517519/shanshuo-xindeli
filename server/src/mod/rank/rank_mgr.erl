%%----------------------------------------------------
%  排行榜管理进程
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(rank_mgr).
-behaviour(gen_server).
-export([lookup/1, clear/1]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {}).
-include("common.hrl").
-include("rank.hrl").

%% @doc 查询排行榜
-spec lookup(non_neg_integer()) -> #rank{}.
lookup(Type) ->
    case catch ets:lookup(sys_rank, Type) of
        [Rank = #rank{list = List}] when Type >= 1000 -> Rank#rank{list = ver_list(List, [])};
        [Rank] -> Rank;
        _ -> #rank{type = Type}
    end.

%% @doc 清空排行榜
-spec clear(all|pos_integer()|[pos_integer()]) -> ok.
clear(Types) ->
    info({clear, Types}).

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
    dets:open_file(sys_rank, [{file, "./dets/sys_rank.dets"}, {keypos, #rank.type}, {type, set}]),
    ets:new(sys_rank, [set, named_table, public, {keypos, #rank.type}]),
    put(zone_pids, [begin {ok, Pid1} = rank_zone:start(I), {I, Pid1} end || I <- [1,2,3,4,5, 1001,1002,1003,1004,1005]]),
    load_data(),
    util:set_timer(save_timer, 600, save),
    util:set_timer(zero_timer, {0,0,1}, zero),
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

%% 清空排行榜
handle_info({clear, Types}, State) ->
    do_clear(Types),
    {noreply, State};

handle_info(save, State) ->
    do_save(),
    util:set_timer(save_timer, util:rand(400, 600), save),
    {noreply, State};

%% 0点更新
handle_info(zero, State) ->
    ?INFO("排行榜0点处理"),
    util:set_timer(zero_timer, {0,0,1}, zero),
    do_zero(?rank_all_types),
    {noreply, State};

handle_info({sync_cluster_rank, [_RankType, RankRecord]}, State) when is_record(RankRecord, rank)->
    ?DEBUG("sync_cluster_rank ~w, ~w",[_RankType, RankRecord]),
    ets:insert(sys_rank, RankRecord),
    {noreply, State};

handle_info({all_info, Info}, State) ->
    [Pid ! Info || {_, Pid} <- get(zone_pids)],
    {noreply, State};

handle_info(_Info, State) ->
    ?INFO("other info ~w",[_Info]),
    {noreply, State}.

terminate(_Reason, _State) ->
     ?INFO("[~w] 正在关闭...", [?MODULE]),
    do_save(),
    ?INFO("[~w] 关闭完成", [?MODULE]),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%%-----------------------
%% 内部方法
%%-----------------------

%% 0点更新处理
do_zero([]) -> ok;
do_zero([Type | T]) ->
    log_rank:save(Type),
    case rank_zone:cfg(Type) of
        #rank_cfg{nologin = Nologin} when Nologin > 0 ->
            rank_zone:cast(Type, {nologin, Type, ?day_s(Nologin)});
        _ ->
            skip
    end,
    do_zero(T).

%% 清榜处理
do_clear(all) ->
    do_clear(?rank_all_types);
do_clear([Type | T]) ->
    do_clear(Type),
    do_clear(T);
do_clear(Type) ->
    dets:delete(sys_rank, Type),
    rank_zone:cast(Type, {clear, Type}).

%% @doc 数据保存
do_save() ->
    L = ets:tab2list(sys_rank),
    dets:insert(sys_rank, L).

%% 加载数据
load_data() ->
    Fun = fun(Rank) ->
        {ok, NewRank} = ver(Rank),
        rank_zone:update_ets(NewRank),
        continue
    end,
    dets:traverse(sys_rank, Fun).
ver({rank, Type, List, LastVal, Len, IsCross}) ->
    ver({rank, Type, List, LastVal, Len, IsCross, 0});
ver(Rank = #rank{list = List}) ->
    NewList = ver_list(List, []),
    {ok, Rank#rank{list = NewList}}.

ver_list({rank_rc, Ver = 1,
    Id, Idx, Val1, Val2, Val3, Rid, SrvId, Name, Career, Sex, Lev, FaceId,
    VipLev, GuildName, Power, AllPower, Desc, Looks, Ext, Time, IsCross
}) ->
    NewVer = Ver + 1,
    AvatarBaseId = 0,
    Rc = {rank_rc, NewVer,
        Id, Idx, Val1, Val2, Val3, Rid, SrvId, Name, Career, Sex, Lev, FaceId,
        VipLev, GuildName, Power, AllPower, Desc, Looks, Ext, Time, IsCross,
    AvatarBaseId
    },
    ver_list(Rc);
ver_list({rank_rc, Ver = 2,
    Id, Idx, Val1, Val2, Val3, Rid, SrvId, Name, Career, Sex, Lev, FaceId,
    VipLev, GuildName, Power, AllPower, Desc, Looks, Ext, Time, IsCross, AvatarBaseId
}) ->
    NewVer = Ver + 1,
    FaceUpdateTime = 0,
    FaceFile = <<>>,
    Rc = {rank_rc, NewVer,
        Id, Idx, Val1, Val2, Val3, Rid, SrvId, Name, Career, Sex, Lev, FaceId,
        VipLev, GuildName, Power, AllPower, Desc, Looks, Ext, Time, IsCross,
    AvatarBaseId, FaceUpdateTime, FaceFile
    },
    ver_list(Rc);
ver_list(Rc = #rank_rc{ver = ?RANK_RC_VER}) ->
    {ok, Rc}.
ver_list([], Acc) -> 
    lists:reverse(Acc);
ver_list([Rc | Rest], Acc) ->
    {ok, NewRc} = ver_list(Rc),
    ver_list(Rest, [NewRc | Acc]).
