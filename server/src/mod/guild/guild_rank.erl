%%----------------------------------------------------
%  公会排行处理
%% 
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(guild_rank).
-behaviour(gen_server).
-export([
    get_rank_idx/1
    ,get_rank_list_last_time/0
    ,get_rank_list/0
    ,in_rank/1
    ,exit_rank/1
    ,exit_guild/2
]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {last_time = 0, rank_list = []}).
-include("common.hrl").
-include("guild.hrl").
-include("rank.hrl").

%% @doc 获取指定排名
-spec get_rank_idx(guild_id()) -> non_neg_integer().
get_rank_idx(Gid) ->
    case ets:lookup(guild_rank, Gid) of 
        [{_, Idx}] -> Idx;
        _ -> 0
    end.

%% 获取排行榜最后更新时间
get_rank_list_last_time() ->
    case call(get_rank_list_last_time) of 
        {ok, T} -> T;
        _ -> 0
    end.

%% @doc 获取排行榜
-spec get_rank_list() -> list().
get_rank_list() ->
    case call(get_rank_list) of 
        {ok, _, RankList} -> RankList;
        _ -> []
    end.

%% @doc 公会上榜处理
-spec in_rank(#guild{}) -> ok.
in_rank(#guild{id = Gid, name = Gname, lev = Lev, exp = Exp, leader_name = LeaderName, leader_id = LeaderId, members_max = MembersMax, members_num = MembersNum, create_time = CreateTime, apply_lev = ApplyLev, apply_type = ApplyType, power = Power, members = Members, apply_power = ApplyPower}) ->
    M = #guild_member{face = Face, lev = RLev, avatar_bid = AvatarId, look_id = LookId, face_update_time = FaceUpdateTime, face_file = FaceFile} = lists:keyfind(LeaderId, #guild_member.id, Members),
    ets:insert(guild_leader, {Gid, #{name=>Gname, lev=>Lev, power=>Power, leader =>M}}),
    info({in_rank, #guild_rank{id = Gid, name = Gname, lev = Lev, exp = Exp, leader_name = LeaderName, leader_id = LeaderId, members_max = MembersMax, members_num = MembersNum, create_time = CreateTime, apply_lev = ApplyLev, apply_type = ApplyType, power = Power, leader_face = Face, leader_lev = RLev, leader_avatar_bid = AvatarId, leader_look_id = LookId, leader_face_update_time = FaceUpdateTime, leader_face_file = FaceFile, apply_power = ApplyPower}}).

%% @doc 公会下榜处理
-spec exit_rank(guild_id()) -> ok.
exit_rank(GuildId) ->
    info({exit_rank, GuildId}),
    ok.

%% @doc 角色退公会
-spec exit_guild(guild_id(), role_id()) -> ok.
exit_guild(_GuildId, _RoleId) ->
    ok.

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
    State = #state{},
    ets:new(guild_rank, [set, named_table, public, {keypos, 1}]),
    util:set_timer(zero, {0, 0, 0}, zero),
    util:set_timer(five, {5, 0, 0}, five),
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

%% 获取公会排行榜最后更新时间
handle_call(get_rank_list_last_time, _From, State = #state{last_time = LastTime}) ->
    {reply, {ok, LastTime}, State};

%% 获取公会排行榜
handle_call(get_rank_list, _From, State = #state{last_time = LastTime, rank_list = RankList}) ->
    {reply, {ok, LastTime, RankList}, State};

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

%% 同步跨服排行榜
handle_info(sync_group_rank, State) ->
    util:set_ms_timer(sync_group_rank, util:rand(20000, 40000), do_sync_group_rank),
    {noreply, State};

handle_info(do_sync_group_rank, State = #state{rank_list = RankList}) ->
    [in_cross_rank(G) || G <- RankList],
    {noreply, State};

%% 公会上榜
handle_info({in_rank, G}, State = #state{rank_list = RankList}) ->
    NewRankList = add_to_rank(RankList, G, []),
    in_cross_rank(G),
    {noreply, State#state{rank_list = NewRankList, last_time = date:unixtime()}};

%% 公会退榜
handle_info({exit_rank, GuildId}, State = #state{rank_list = RankList}) ->
    NewRankList = set_rank_index(lists:keydelete(GuildId, #guild_rank.id, RankList), 1, []),
    {noreply, State#state{rank_list = NewRankList, last_time = date:unixtime()}};

%% 0点更新
handle_info(zero, State = #state{rank_list = RankList}) ->
    Fun = fun({_Gid, GPid}) ->
          guild:apply(async, GPid, {guild_handle, zero_update, [null]})
    end,
    log_rank:save(RankList, ?rank_guild),
    [Fun(I) || I <- ets:tab2list(guild_pids)],
    util:set_timer(zero, {0, 0, 0}, zero),
    {noreply, State};

%% 5点更新
handle_info(five, State) ->
    guild:apply(async, all, {guild_handle, five_update, []}),
    util:set_timer(five, {5, 0, 0}, five),
    {noreply, State};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ?INFO("关闭:~w", [_Reason]),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% 增加到排行榜
add_to_rank([], G, L) ->
    NewL = lists:reverse([G | L]),
    set_rank_index(NewL, 1, []);
add_to_rank([#guild_rank{id = Gid} | T], G = #guild_rank{id = Gid}, L) -> %% 同公会 删除旧数据
    add_to_rank(T, G, L);
add_to_rank([G1 = #guild_rank{create_time = CreateTime1, members_num = Num1, lev = Lev1, exp = Exp1, power = Power1} | T], G = #guild_rank{id = Gid, create_time = CreateTime, members_num = Num, lev = Lev, exp = Exp, power = Power}, L) ->
    case {Lev1, Power1, Exp1, Num1, -CreateTime1} >= {Lev, Power, Exp, Num, -CreateTime} of
        true -> add_to_rank(T, G, [G1 | L]);
        _ -> 
            NewL = [lists:reverse(L), G, G1 | lists:keydelete(Gid, #guild_rank.id, T)],
            set_rank_index(NewL, 1, [])
    end.

%% @doc 公会排行
set_rank_index([], _Idx, L) ->
    lists:reverse(L);
set_rank_index([[] | T], Idx, L) ->
    set_rank_index(T, Idx, L);
set_rank_index([[G | T1] | T], Idx, L) ->
    ets:insert(guild_rank, {G#guild_rank.id, Idx}),
    set_rank_index([T1 | T], Idx + 1, [G#guild_rank{index = Idx} | L]);
set_rank_index([G | T], Idx, L) ->
    ets:insert(guild_rank, {G#guild_rank.id, Idx}),
    set_rank_index(T, Idx + 1, [G#guild_rank{index = Idx} | L]).

%% @doc 跨服排行榜
in_cross_rank(#guild_rank{id = Gid, name = Gname, lev = Lev, leader_name = LeaderName, leader_id = LeaderId, members_max = MembersMax, members_num = MembersNum, create_time = CreateTime, power = Power, leader_face = Face, leader_lev = RLev, leader_avatar_bid = AvatarId, leader_look_id = LookId}) ->
    RC = #rank_rc{id = Gid, guild_name = Gname, lev = Lev, power = Power, val1 = Power, val2 = MembersNum, val3 = MembersMax, time = CreateTime, face_id = Face, avatar_bid = AvatarId, all_power = Power, is_cross = true, rid = element(1,LeaderId), srv_id = element(2, LeaderId), name = LeaderName, ext = [#{rlev => RLev}], look_id = LookId},
    rank_zone:in_cross_rank(?rank_guild, Gid, Lev, RC).
