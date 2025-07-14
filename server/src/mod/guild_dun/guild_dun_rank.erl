%%----------------------------------------------------
%   %% 公会副本管理进程
%% 
%% @author liufenglin
%%----------------------------------------------------
-module(guild_dun_rank).
-behaviour(gen_server).
-export([
    update_ets/3
    ,delete_ets/2
    ,get_boss_rank/2
    ,get_guild_rank/0
    ,gui_rank_boss/2
   ]
).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {
}).
-include("common.hrl").
-include("role.hrl").
-include("guild_dun.hrl").
-include("combat.hrl").
-include("guild.hrl").

%% @doc 获取指定boss伤害排行榜
-spec get_boss_rank({pos_integer(), binary()}, pos_integer()) -> list().
get_boss_rank(GuildId, BossId) ->
    case ets:lookup(guild_dun_rank_boss, {GuildId, BossId}) of
        [#guild_dun_rank_boss{list = List}] ->
            List;
        _ ->
            []
    end.

%% @doc 获取公会伤害排行榜
-spec get_guild_rank() -> list().
get_guild_rank() ->
    ets:tab2list(guild_dun_rank_guild).

%% @doc  更新ets|dets信息
-spec update_ets(atom(), any(), ets | dets | all) -> ok.
update_ets(Tab, Data, ets) ->
    ets:insert(Tab, Data);
update_ets(Tab, Data, dets) ->
    dets:insert(Tab, Data);
update_ets(Tab, Data, all) ->
    ets:insert(Tab, Data),
    dets:insert(Tab, Data).

%% @doc  更新ets|dets信息
-spec delete_ets(atom(), any()) -> ok.
delete_ets(Tab, Data) ->
    ets:delete(Tab, Data),
    dets:delete(Tab, Data).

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
    %% 公会副本数据
    dets:open_file(guild_dun_rank_guild, [{file, "./dets/guild_dun_rank_guild.dets"}, {keypos, #guild_dun_rank_guild.gid}]),
    ets:new(guild_dun_rank_guild, [set, named_table, public, {keypos, #guild_dun_rank_guild.gid}]),
    ets:from_dets(guild_dun_rank_guild, guild_dun_rank_guild),
    %% 公会副本数据
    dets:open_file(guild_dun_rank_boss, [{file, "./dets/guild_dun_rank_role.dets"}, {keypos, #guild_dun_rank_boss.boss_id}]),
    ets:new(guild_dun_rank_boss, [set, named_table, public, {keypos, #guild_dun_rank_boss.boss_id}]),
    do_init_guild_dun_rank(),
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

%%%% 重置处理
%%handle_info(reset, State) ->
%%    ets:delete_all_objects(guild_dun_rank_guild),
%%    dets:delete_all_objects(guild_dun_rank_guild),
%%    ets:delete_all_objects(guild_dun_rank_boss),
%%    dets:delete_all_objects(guild_dun_rank_boss),
%%    {noreply, State};
%%
%%%% 重置处理
%%handle_info(day_reset, State) ->
%%    F = fun(Data = #guild_dun_rank_guild{}, Acc) ->
%%        [Data#guild_dun_rank_guild{day_dps = 0}|Acc]
%%    end,
%%    NewList = ets:foldl(F, [], guild_dun_rank_guild),
%%    update_ets(guild_dun_rank_guild, NewList, all),
%%    {noreply, State};

%% 挑战后刷新排行榜
handle_info({update, Gid, GName, MaxFid, IsKill}, State) ->
    case IsKill of
        true ->
            gui_rank_guild(Gid, GName, MaxFid);
        _ ->
            ok
    end,
    {noreply, State};

%% 挑战后刷新排行榜
handle_info({ref_day_dps, Gid, Dps}, State) ->
    case ets:lookup(guild_dun_rank_guild, Gid) of
        [Data] ->
            NewData = Data#guild_dun_rank_guild{day_dps = Dps},
            update_ets(guild_dun_rank_guild, NewData, all);
        _ ->
            ok
    end,
    {noreply, State};

%% 挑战后刷新排行榜
handle_info({update, Data = #guild_dun_rank_role{all_dps = Dps}, Gid}, State) when Dps > 0 ->
    gui_rank_boss(Data, Gid),
    {noreply, State};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

gui_rank_boss(Data = #guild_dun_rank_role{r_id = Id, boss_id = BossId, all_dps = Dps}, Gid) ->
    case ets:lookup(guild_dun_rank_boss, {Gid, BossId}) of
        [BossRank = #guild_dun_rank_boss{list = List}] ->
            MinDps = list_util:keyfind(100, #guild_dun_rank_role.rank, List, 0),
            case Dps =< MinDps andalso lists:keyfind(Id, #guild_dun_rank_role.r_id, List) == false of
                true ->
                    ok;
                _ ->
                    NewList = lists:keystore(Id, #guild_dun_rank_role.r_id, List, Data),
                    NewListT = list_util:mkeysort2([{r, #guild_dun_rank_role.all_dps}, {s, #guild_dun_rank_role.time}], NewList),
                    NewListT2 = do_rand2(1, NewListT, []),
                    NewBossRank = BossRank#guild_dun_rank_boss{list = NewListT2},
                    update_ets(guild_dun_rank_boss, NewBossRank, all)
            end;
        _ ->
            NewBossRank = #guild_dun_rank_boss{boss_id = {Gid, BossId}, list = [Data#guild_dun_rank_role{rank = 1}]},
            update_ets(guild_dun_rank_boss, NewBossRank, all)
    end.


gui_rank_guild(Gid, GName, MaxFid) ->
    List = ets:tab2list(guild_dun_rank_guild),
    MinFid = list_util:keyfind(100, #guild_dun_rank_guild.rank, List, 0),
    {GuildLeaderName, LeaderId} =
    case guild_lib:get_leader(Gid) of
        {ok, #{leader := #guild_member{id = LeaderIdT, name = M}}} ->
            {M, LeaderIdT};
        _ -> {<<>>, {0, <<>>}}
    end,
    GuildRankData = #guild_dun_rank_guild{gid = Gid, max_id = MaxFid, r_name = GuildLeaderName, leader_id = LeaderId, name = GName, time = date:unixtime()},
    case MaxFid=<MinFid andalso lists:keyfind(Gid, #guild_dun_rank_guild.gid, List) == false of
        true ->
            ok;
        _ ->
            NewList = lists:keystore(Gid, #guild_dun_rank_guild.gid, List, GuildRankData),
            NewListT = list_util:mkeysort2([{r, #guild_dun_rank_guild.max_id}, {s, #guild_dun_rank_guild.time}], NewList),
            NewListT2 = do_rand(1, NewListT, []),
            update_ets(guild_dun_rank_guild, NewListT2, all)
    end.

do_rand(_, [], L) ->
    L;
do_rand(N, [Data|List], L) ->
    NewData = Data#guild_dun_rank_guild{rank = N},
    do_rand(N + 1, List, [NewData | L]).

do_rand2(_, [], L) ->
    L;
do_rand2(N, [Data|List], L) ->
    NewData = Data#guild_dun_rank_role{rank = N},
    do_rand2(N + 1, List, [NewData | L]).

%%版本转换公会副本
do_init_guild_dun_rank() ->
    %%版本转换
    case dets:first(guild_dun_rank_boss) of
        '$end_of_table' ->
            ?INFO("没有数据需要加载"),
            [];
        _ ->
            dets:traverse(guild_dun_rank_boss,
                fun(C) ->
                    case guild_dun_ver:do_boss(C) of
                        {false, Reason} ->
                            ?ERR("公会副本数据转换失败:~w",[Reason]),
                            {done, false};
                        {ok, NewC} ->
                            ets:insert(guild_dun_rank_boss, NewC),
                            dets:insert(guild_dun_rank_boss, NewC),
                            continue
                    end
                end
            )
    end.
