%%----------------------------------------------------
%   %% 公会副本管理进程
%% 
%% @author liufenglin
%%----------------------------------------------------
-module(guild_dun_mgr).
-behaviour(gen_server).
-export([
    get_guild_dun/1
    ,get_guild_dun_by_pid/1
    ,update_ets/3
    ,delete_ets/2
    ,five_plush/0
    ,five_plush_by_gid/1
   ]
).
-export([
    gm_selete_max_gid/0
]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {
}).
-include("common.hrl").
-include("role.hrl").
-include("guild_dun.hrl").
-include("combat.hrl").
-include("activity.hrl").
-include_lib("stdlib/include/ms_transform.hrl").

%% @doc 查询大于指定章节的副本数据
-spec gm_selete_max_gid() -> ok.
gm_selete_max_gid() ->
    ets:select(guild_dun, ets:fun2ms(fun(#guild_dun{id = Id, f_id = Fid, unit_hp = Hps}) when Fid >= 70  -> {Id, Fid, Hps} end), 50).

%% @doc 公会副本5点时结算
-spec five_plush() -> ok.
five_plush() ->
    Week = date:day_of_the_week(),
    case Week == 1 of
        true ->
            Fun =
                fun({Gid, Pid}, Acc) ->
                    guild_dun:info(Pid, reset),
                    guild_member:mems_apply(Pid, all, {guild_member, set, [{set_first}]}),
                    [Gid|Acc]
                end,
            ets:foldl(Fun, [], guild_dun_pids),
            guild_dun_rank:info(reset),
            ok;
        _ ->
            Fun =
                fun({Gid, Pid}, Acc) ->
                    guild_dun:info(Pid, day_reset),
                    [Gid|Acc]
                end,
            ets:foldl(Fun, [], guild_dun_pids),
            guild_dun_rank:info(day_reset),
            ok
    end.
%% @doc 公会副本5点时结算
-spec five_plush_by_gid(tuple()) -> ok.
five_plush_by_gid(Gid) ->
    case catch ets:lookup(guild_dun_pids, Gid) of
        [{Gid, Pid}] -> guild_dun:info(Pid, reset);
        _ -> false
    end,
    ok.

%% @doc 获取公会副本信息
-spec get_guild_dun(pos_integer()) -> false | {ok, #guild_dun{}}.
get_guild_dun(Id) ->
    case catch ets:lookup(guild_dun, Id) of 
        [RF = #guild_dun{}] -> RF;
        _ -> false 
    end.

%% @doc 获取公会副本信息
-spec get_guild_dun_by_pid(pos_integer()) -> false | {ok, #guild_dun{}}.
get_guild_dun_by_pid(Pid) when is_pid(Pid) ->
    case ets:match_object(guild_dun_pids, {_ = '-', Pid}) of
        [{Gid, Pid}] -> {ok, get_guild_dun(Gid)};
        [] -> {error, guild_not_exists};
        _ -> {error, fail}
    end.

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
    dets:open_file(guild_dun, [{file, "./dets/guild_dun.dets"}, {keypos, #guild_dun.id}]),
    ets:new(guild_dun, [set, named_table, public, {keypos, #guild_dun.id}]),
    %% 公会副本进程列表
    ets:new(guild_dun_pids, [set, named_table, public, {keypos, 1}]),
    do_init(),
    %% 兼容boss血量
    do_init2(),
    %% 启动
%%    self() ! double_time,
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

do_init() ->
    Fun = fun(GuildDun, Acc) ->
              case is_record(GuildDun,guild_dun) of
                  true ->
                      [GuildDun|Acc];
                  _ ->
                      {ok, NewGuildDun} = guild_dun_ver:dun_ver(GuildDun),
                      [NewGuildDun | Acc]
              end
          end,
    List = dets:foldl(Fun, [], guild_dun),
    ets:insert(guild_dun, List),
    dets:insert(guild_dun, List).

%% 兼容修改boss血量
do_init2() ->
    Fun = fun(GuildDun = #guild_dun{f_id = FId, boss_list = BossList, unit_hp = UnitHp}, Acc) ->
                  DataBossList = guild_dun_data:get_boss_ids(FId),
                  Fun = fun({BossId, BossHp}, Acc1) ->
                                case lists:keyfind(BossId, 1, DataBossList) of
                                    {BossId, DataHp} when BossHp>DataHp ->
                                        [{BossId, DataHp}|Acc1];
                                    _ ->
                                        [{BossId, BossHp}|Acc1]
                                end
                        end,
                  NewBossList = lists:foldl(Fun, [], BossList),
                  Fun2 = fun({BossIdT1, MonList}, Acc2) ->
                                 {_, BossHpNow} = case lists:keyfind(BossIdT1, 1, NewBossList) of
                                                      {_, BossHpNow1} ->
                                                          {BossIdT1, BossHpNow1};
                                                      _ ->
                                                          case BossIdT1 of
                                                              {BossIdT11, _} ->
                                                                  case lists:keyfind(BossIdT11, 1, NewBossList) of
                                                                      {_, BossHpNow12} ->
                                                                          {BossIdT11, BossHpNow12};
                                                                      _ ->
                                                                          {BossIdT1, 0}
                                                                  end
                                                          end
                                                  end,
                                 NewMonList = [{MonId, BossHpNow}||{MonId, _}<-MonList],
                                 [{BossIdT1, NewMonList}|Acc2]
                         end,
                  NewUnitHp = lists:foldl(Fun2, [], UnitHp),
                  NewGuildDun = GuildDun#guild_dun{boss_list = NewBossList, unit_hp = NewUnitHp},
                  [NewGuildDun|Acc]
          end,
    List = dets:foldl(Fun, [], guild_dun),
    ets:insert(guild_dun, List),
    dets:insert(guild_dun, List).

init_unit_hp(FId) ->
    BossList = guild_dun_data:get_boss_ids(FId),
    init_unit_hp(BossList, []).
init_unit_hp([], L) ->
    L;
init_unit_hp([{BossId, _}|BossList], L) ->
    UnitHp = case guild_dun_data:get_unit_id(BossId) of
        undefine -> 
            [];
        UnitId ->
            case unit_monster:gen_fight_objects(20,UnitId) of
                [] -> 
                    [];
                [DefendList | _] ->
                    [{MonBid, HpMax}||#fight_object{object_bid = MonBid, hp_max = HpMax}<-DefendList]
            end
    end,
    init_unit_hp(BossList, [{BossId, UnitHp}|L]).

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

%%handle_info(double_time, State) ->
%%    case get_double_time() of
%%        {StartTime, EndTime, TimeRef} ->
%%            role_group:apply(world, {guild_dun_lib, push_is_double, []}),
%%            activity_global:set_and_push(?activity_guild_dun_double, ?activity_status_start, [date:unixtime() + TimeRef]),
%%            put(guild_dun_double_time, erlang:send_after(TimeRef * 1000, self(), double_time)),
%%            ?DEBUG("公会副本双倍开启"),
%%            Msg = color:msg(?T("~ts的双倍奖励时间已经开始（~ts-~ts），请冒险者们抓紧时间！"), [{string, {blue, ?T("“公会副本”")}}, {time, {green, StartTime}}, {time, {green, EndTime}}]),
%%            notice:broadcast(rumor, Msg);
%%        _ ->
%%            activity_global:set_and_push(?activity_guild_dun_double, ?activity_status_end, [0]),
%%            put(guild_dun_double_time, erlang:send_after(get_double_end_time(), self(), double_time)),
%%            ok
%%    end,
%%    {noreply, State};
handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%%get_double_end_time() ->
%%    TimeList = guild_dun_data:const(double_time),
%%    Times = [Start || {Start, _}<- TimeList],
%%    Time = date:next_diff(Times),
%%    Time * 1000.
%%
%%get_double_time() ->
%%    Now = date:unixtime(),
%%    Times = guild_dun_data:const(double_time),
%%    get_double_time(Times, Now).
%%get_double_time([], _Now) ->
%%    false;
%%get_double_time([{StartTime, EndTime} | Other], Now) ->
%%    Time1 = date:next_diff(StartTime),
%%    Time2 = date:next_diff(EndTime),
%%    case Time2 >= Time1 of
%%        true ->
%%            get_double_time(Other, Now);
%%        _ ->
%%            {StartTime, EndTime, Time2}
%%    end.
