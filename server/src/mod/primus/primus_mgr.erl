%%----------------------------------------------------
%% 最强仙尊——神殿玩法-管理进程
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(primus_mgr).
-behaviour(gen_server).
-export([is_on_pos/1, lookup/1, get_logs/1, async_exec/3, merge_convert/1]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {}).
-include("common.hrl").
-include("primus.hrl").

%% @doc 查看信息
-spec is_on_pos (RoleId::non_neg_integer()) -> true | false.
is_on_pos(RoleId) ->
    case ets:match_object(primus, #primus{role_id = RoleId, _ = '_'}) of
        [_ | _] -> true;
        _ -> false
    end.

%% @doc 查看信息
-spec lookup(Pos::non_neg_integer()) -> {ok, #primus{}} | false.
lookup(Pos) ->
    case ets:lookup(primus, Pos) of
        [P] -> {ok, P};
        _ -> false 
    end.

%% @doc 获取指定位置日志
-spec get_logs(Pos::non_neg_integer()) -> list().
get_logs(Pos) ->
    case ets:lookup(primus_log, Pos) of
        [{Pos,L}] -> [ver_log(I) || I <- L];
        _ -> []
    end.

%% @doc 异步管理进程操作处理
-spec async_exec(atom(), atom(), list) -> ok.
async_exec(Mod, Fun, Args) ->
    info({async, Mod, Fun, Args}).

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
    d_ets_lib:new_d_ets(primus, "dets/primus.dets", #primus.pos, set),
    d_ets_lib:load_dets_to_ets(primus, fun(D) -> ver(D) end),
    d_ets_lib:new_d_ets(primus_log, "dets/primus_log.dets", 1, set),
    d_ets_lib:load_dets_to_ets(primus_log, undefined),
    do_init(),
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

%% 重置处理
handle_info(gm_reset, State) ->
    ?INFO("数据重置处理"),
    ets:delete_all_objects(primus),
    ets:delete_all_objects(primus_log),
    do_init(),
    {noreply, State};

%% 进化处理
handle_info({gm_uplev, Pos, Lev}, State) ->
    case primus_data:get_unit({Pos, Lev}) of
        Data when is_map(Data) ->
            {ok, P} = primus_mgr:lookup(Pos),
            NewP = P#primus{num = Lev},
            d_ets_lib:save_d_ets(primus, NewP),
            ok;
        _ ->
            notice:alert(?T("不存在的神殿数据"))
    end,
    {noreply, State};

%% 异常操作处理
handle_info({async, Fun, Mod, Args}, State) ->
    try
        apply(Fun, Mod, Args)
    catch
        X:T -> ?ERR("exec_fun:~w,~w, error:~w,~w ~w", [Fun, Mod, X, T, erlang:get_stacktrace()])
    end,
    {noreply, State};

handle_info(_Info, State) ->
    ?ERR("接收到非法信息:~w", [_Info]),
    {noreply, State}.

terminate(_Reason, _State) ->
    d_ets_lib:save(primus),
    d_ets_lib:save(primus_log),
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% @doc 初始化
do_init() -> 
    case ets:info(primus, size) of 
        0 ->
            [init_primus(Pos) || Pos <- primus_data:list()];
        _ -> pass 
    end.
init_primus(Pos) ->
    honor_mgr:clear({primus, Pos}),
    #{look_id := LookId} = primus_data:get(Pos),
    D = #primus{pos = Pos, look_id = LookId},
    d_ets_lib:save_d_ets(primus, D).

%% 合服数据合并
merge_convert(P = #primus{pos = Pos, num = Num}) ->
    case ets:lookup(primus, Pos) of
        [P1 = #primus{num = Num1}] when Num1 < Num->  %% 保留进化次数小的值
            #{look_id := LookId1} = primus_data:get(Pos),
            NewP = P1#primus{role_id = {0,<<>>}, name = <<>>, lev = 0, face_id = 0, look_id = LookId1},
            ets:insert(primus, NewP),
            dets:insert(primus, NewP),
            {ok, NewP};
        _ ->
            #{look_id := LookId1} = primus_data:get(Pos),
            NewP = P#primus{role_id = {0,<<>>}, name = <<>>, lev = 0, face_id = 0, look_id = LookId1},
            ets:insert(primus, NewP),
            dets:insert(primus, NewP),
            {ok, NewP}
    end;
merge_convert(P) ->
    %% 若有版本转换的操作，最好也加在这里，参考merge_dets_guild
    {ok, P}.

ver({primus, Pos, Num, Status, LookId, RoleId, Name, Lev, FaceId, Power}) ->
    FaceUpdateTime = 0,
    FaceFile = <<>>,
    ver({primus, Pos, Num, Status, LookId, RoleId, Name, Lev, FaceId, Power, FaceUpdateTime, FaceFile});
ver(P = #primus{}) ->
    {ok, P}.

ver_log({primus_log, RoleId, Name, Lev, FaceId, Power, Num, ReplayId, FormationType, FormationLev, PartnerList, Time, Ret}) ->
    FaceUpdateTime = 0,
    FaceFile = <<>>,
    ver_log({primus_log, RoleId, Name, Lev, FaceId, Power, Num, ReplayId, FormationType, FormationLev, PartnerList, Time, Ret, FaceUpdateTime, FaceFile});
ver_log(Log = #primus_log{}) ->
    Log.
