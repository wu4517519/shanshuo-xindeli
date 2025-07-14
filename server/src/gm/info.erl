%%----------------------------------------------------
%% 系统信息查看和导出
%% 
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(info).
-behaviour(gen_server).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-export([
        start_link/0
        ,auto/0
        ,i/0
        ,ets/0
        ,ets/1
        ,ets/2
        ,dets/0
        ,dets/1
        ,dets/2
        ,guild/0
        ,map/0
        ,count_map/0
        ,map_roles/0
        ,map_roles/1
        ,unit/0
        ,unit/1
        ,count_proto/1
        ,count_info/1
        ,p/1
        ,roles/0
        ,roles/1
        ,roles/2
        ,lev_roles/0
        ,top/3
        ,dump/1
        ,dump/2
        ,ptop/1
        ,ptop/3
        ,eprof_start/0
        ,eprof_start/2
        ,eprof_stop/0
        ,eprof_stop/1
        ,unpack/1
        ,unpack/2
        ,unpack_bin/1
        ,print_pack/1
        ,cprof/0
        ,cprof/1
        ,cprof/2
        ,to_string/1
        ,help/0
        ,log/0
        ,flog/0
        ,xrefr/0
        ,eflame/2
    ]
).
-include("common.hrl").
-include("role.hrl").
-include("pos.hrl").
-include("link.hrl").
-include("ip_info.hrl").
-include("role_online.hrl").
-include("xrefr.hrl").
-include("guild.hrl").
-include("unit.hrl").
-include("map.hrl").
-record(state, {}).

%% ----------------------------------------------------
%% 外部接口
%% ----------------------------------------------------
%% string:tokens( binary_to_list(erlang:system_info(info)),"\n").

help() ->
    util:cn("===============================================================~n"),
    util:cn("info:ptop(reds).                   按CPU使用排序~n"),
    util:cn("info:ptop(mem).                    按内存使用排序~n"),
    util:cn("info:ptop(queue).                  按消息阻塞使用排序~n"),
    util:cn("info:i().                          当前节点情况 包括在线人数~n"),
    util:cn("info:set_lev(role_id(), Lev).      设置角色等级~n"),
    util:cn("info:p(pid() | atom() | list()).   查看进程信息~n"),
    util:cn("info:ets()->ets(size).             查看ets信息~n"),
    util:cn("info:ets(size | mem | pmem | reds | queue). 查看ets信息~n"),
    util:cn("info:dets()->dets(size).           查看dets信息~n"),
    util:cn("info:dets(size | fsize | pmem | reds | queue). 查看dets信息~n"),
    util:cn("info:count_proto(list() | pid()).  统计连接进程协议号发包信息~n"),
    util:cn("info:count_info(list() | pid()).   统计进程信息~n"),
    util:cn("info:roles() -> roles(recv_cnt, 30).     角色信息~n"),
    util:cn("info:roles(Num) -> roles(recv_cnt,Num).  角色信息~n"),
    util:cn("info:roles(Type, Num).                   角色信息 Type:mem | queue | reds | lev | send_cnt | recv_cnt~n"),
    util:cn("info:dump(info | procs | ip).            导出指定信息~n"),
    util:cn("info:dump(top, reds | queue | mem).      导出指定信息~n"),
    util:cn("info:dump(proc, atom() | pid() | list()).导出指定信息~n"),
    util:cn("info:eprof_start().                      开始eprof分析当前进程数据~n"),
    util:cn("info:eprof_start(pid, Pids).             开始eprof分析指定进程数据~n"),
    util:cn("info:eprof_start(role, role_id()).       开始eprof分析角色进程数据~n"),
    util:cn("info:eprof_stop() -> eprof_stop(\"eprof_analyze\"). 结束eprof分析角色进程数据~n"),
    util:cn("info:eprof_stop(FileName).               结束eprof分析角色进程数据~n"),
    util:cn("info:cprof() -> cprof(mod).              开始cprof分析~n"),
    util:cn("info:cprof(Mod) -> cprof(Mod, 10000).    开始cprof分析~n"),
    util:cn("info:cprof(mod | f, Time)                开始cprof分析~n"),
    util:cn("info:unpack(Bin)                         解析数据包~n"),
    util:cn("info:print_pack(Bin)                     打印数据包~n"),
    util:cn("info:to_string(any())                    转换成可识别字符串~n"),
    util:cn("info:lev_roles()                         统计各等级角色信息~n"),
    util:cn("info:roles_call()                        统计角色调用信息~n"),
    util:cn("info:log()                               查看日志系统状态"),
    util:cn("===============================================================~n"),
    ok.

%% 启动
start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

%% 自动定时打印信息开关
auto() ->
    ?MODULE ! auto.

%% @doc 查看系统当前的综合信息
-spec i() -> ok.
i() ->
    %% W = erlang:system_info(wordsize),
    SchedId      = erlang:system_info(scheduler_id),
    SchedNum     = erlang:system_info(schedulers),
    ProcCount    = erlang:system_info(process_count),
    ProcLimit    = erlang:system_info(process_limit),
    ProcMemUsed  = trunc(erlang:memory(processes_used) / 1024 / 1024),
    ProcMemAlloc = trunc(erlang:memory(processes) / 1024 / 1024),
    EtsMem       = trunc(erlang:memory(ets) / 1024 / 1024),
    BinMem       = trunc(erlang:memory(binary) / 1024 / 1024),
    SysMem       = trunc(erlang:memory(system) / 1024 / 1024),
    MemTot       = trunc(erlang:memory(total) / 1024 / 1024),
    AtomMemAlloc   = trunc(erlang:memory(atom) / 1024),
    AtomMemUsed    = trunc(erlang:memory(atom_used) / 1024),
    CodeMem        = trunc(erlang:memory(code) / 1024 / 1024),
    RoleNum      = ets:info(role_id_index, size),
    RobotNum     = ets:info(role_robot, size),
    NodesNum     = ets:info(srv_id, size),
    GuildNum     = ets:info(guild_list, size),
    MailNum      = dets:info(mailbox, size),
    FriendRoleNum= ets:info(role_friend, size),
    CFriendRoleNum= ets:info(role_friend_cross, size),
    FriendNum    = ets:info(friends, size),
    ArenaNum    = ets:info(arena_role, size),
    CombatReplayNum    = ets:info(combat_replay_reference, size),
    CombatNum = sys_env:get(combat_num),
    util:cn(
        "   当前节点:                             ~40w~n"
        "   Scheduler id:                         ~40w~n"
        "   Num scheduler:                        ~40w~n"
        "   Erlang进程已使用的内存(mb):           ~40w~n"
        "   已分配给Erlang进程的内存(mb):         ~40w~n"
        "   已分配给虚拟机的内存总量(mb):         ~40w~n"
        "   已分配给ETS的内存(mb):                ~40w~n"
        "   已分配给binary的内存(mb):             ~40w~n"
        "   已分配给system的内存(mb):             ~40w~n"
        "   Atom(kb):                             ~40w~n"
        "   Atom(Used)(kb):                       ~40w~n"
        "   Code(mb):                             ~40w~n"
        "   可创建进程数量上限:                   ~40w~n"
        "   当前节点中的进程总数:                 ~40w~n"
        "   集群中的节点总数:                     ~40w~n"
        "   当前节点在线角色数:                   ~40w~n"
        "   当前节点角色机器人数:                 ~40w~n"
        "   当前节点联盟数:                       ~40w~n"
        "   当前节点未投递邮件数:                 ~40w~n"
        "   当前节点好友信息数:                   ~40w~n"
        "   当前节点跨服好友信息数:               ~40w~n"
        "   当前节点好友关系数:                   ~40w~n"
        "   当前节点竞技人数:                     ~40w~n"
        "   当前节点录像引用:                     ~40w~n"
        "   当前节点战斗数量:                     ~40w~n"
        ,[node(), SchedId, SchedNum, ProcMemUsed, ProcMemAlloc, MemTot, EtsMem, BinMem, SysMem, AtomMemAlloc, AtomMemUsed, CodeMem, ProcLimit, ProcCount, NodesNum, RoleNum, RobotNum, GuildNum, MailNum, FriendRoleNum, CFriendRoleNum, FriendNum, ArenaNum, CombatReplayNum, CombatNum]
    ).

%% 信息转换
to_string(Info) when is_atom(Info) -> io_lib:format("~w", [Info]);
to_string(Info) when is_integer(Info) -> io_lib:format("~w", [Info]);
to_string(Info) when is_float(Info) -> io_lib:format("~w", [Info]);
to_string(Info) when is_pid(Info) -> io_lib:format("~w", [Info]);
to_string(Info) when is_binary(Info) -> io_lib:format("\"~ts\"", [unicode:characters_to_list(Info)]);
to_string(Info) when is_tuple(Info) -> 
    L = tuple_to_list(Info),
    S = string:join([to_string(I) || I <- L], ","),
    io_lib:format("{~ts}", [S]);
to_string(Info) when is_list(Info) ->
    case catch io_lib:format("\"~ts\"", [Info]) of 
        {'EXIT', _} ->
            S = string:join([to_string(I) || I <- Info], ","),
            io_lib:format("[~ts]", [S]);
        S ->
            S 
    end;
to_string(Info) -> io_lib:format("~w", [Info]).

%% 打印协议包
print_pack(Bin) -> 
    L = unpack(Bin),
    L1 = [{Len, Code, Data} || {Len, Code, Data, _Bin} <- L],
    util:cn(to_string(L1)).

%% @doc 指定进程信息
p(undefined) -> undefined;
p(Pid) when is_atom(Pid) -> p(whereis(Pid));
p(Pid) when is_list(Pid) -> p(list_to_pid(Pid));
p(Pid) when is_pid(Pid) -> erlang:process_info(Pid).

%% @doc 显示ETS相关信息
ets() -> ets(size).
ets(SortKeys) -> ets(SortKeys, 1000).
ets(size, Len) -> ets([2, 4], Len);
ets(mem, Len) -> ets([4, 2], Len);
ets(pmem, Len) -> ets([4, 6], Len);
ets(reds, Len) -> ets([4, 7], Len);
ets(queue, Len) -> ets([4, 8], Len);
ets(SortKeys = [_ | _], Len) ->
    L = ets:all(),
    F1 = fun(Tab) ->
            Pid = ets:info(Tab, owner),
            Mem = case process_info(Pid, memory) of
                {_, V1} -> round(V1 / 1024);
                _ -> 0
            end,
            Reds = case process_info(Pid, reductions) of
                {_, V2} -> round(V2 / 1000);
                _ -> 0
            end,
            MsgLen = case process_info(Pid, message_queue_len) of
                {_, V4} -> V4;
                _ -> 0
            end,
            {Tab, ets:info(Tab, memory), Pid, ets:info(Tab, size), ets:info(Tab, type), Mem, Reds, MsgLen}
    end,
    L1 = [F1(Tab) || Tab <- L],
    L2 = util:keys_sort(SortKeys, L1),
	L3 = lists:sublist(L2, Len),
    ?P("已启动的ETS总数: ~w~n", [length(L)]),
    ?P("ETS总内存(mem): ~w~n", [lists:sum([element(2,I) || I <- L1])]),
    ?P("ETS进程总内存(pmem): ~w~n", [lists:sum([element(6,I)*1024 || I <- L1])]),
    ?P("---------------------------------------------------------------------------------------------------------~n"),
    ?P("~30ts ~12ts ~20ts ~12ts ~15ts ~12ts ~12ts ~12ts~n", ["name", "memory", "owner", "size", "type", "Pmem(kb)", "Preds(k)", "Pmsg"]),
    F2 = fun(H) ->
            ?P("~30w ~12w ~20w ~12w ~15w ~12w ~12w ~12w~n", tuple_to_list(H))

    end,
    lists:map(F2, L3),
    ok.

%% @doc 显示DETS相关信息
dets() -> dets(size).
dets(SortKeys) -> dets(SortKeys, 1000).
dets(size, Len) -> dets([5, 3], Len);
dets(fsize, Len) -> dets([3, 5], Len);
dets(pmem, Len) -> dets([3, 6], Len);
dets(reds, Len) -> dets([3, 7], Len);
dets(queue, Len) -> dets([3, 8], Len);
dets(SortKeys = [_ | _], Len) ->
    L = dets:all(),
    F1 = fun(Tab) ->
            Pid = dets_server:get_pid(Tab),
            Mem = case process_info(Pid, memory) of
                {_, V1} -> round(V1 / 1024);
                _ -> 0
            end,
            Reds = case process_info(Pid, reductions) of
                {_, V2} -> round(V2 / 1000);
                _ -> 0
            end,
            MsgLen = case process_info(Pid, message_queue_len) of
                {_, V4} -> V4;
                _ -> 0
            end,
            {Tab, Pid, dets:info(Tab, size), dets:info(Tab, type), dets:info(Tab, file_size), Mem, Reds, MsgLen, dets:info(Tab, filename)}
    end,
    L1 = [F1(Tab) || Tab <- L],
    L2 = util:keys_sort(SortKeys, L1),
	L3 = lists:sublist(L2, Len),
    ?P("已启动的DETS总数: ~w~n", [length(L)]),
    ?P("DETS进程总内存(pmem): ~w~n", [lists:sum([element(6,I)*1024 || I <- L1])]),
    ?P("---------------------------------------------------------------------------------------------------------~n"),
    ?P("~30ts ~10ts ~12ts ~15ts ~12ts ~12ts ~12ts ~12ts ~40ts~n", ["name", "pid", "size", "type", "file_size", "Pmem(kb)", "Preds(k)", "Pmsg", "filename"]),
    F2 = fun(H) ->
            ?P("~30w ~10w ~12w ~15w ~12w ~12w ~12w ~12w ~40ts~n", tuple_to_list(H))
    end,
    lists:map(F2, L3),
    ok.

%% 新日志
flog() -> 
    ?P("---------------------------------------------------------------------------------------------------------~n"),
    ?P("~50ts ~12ts ~12ts ~12ts ~12ts ~12ts ~12ts ~12ts~n", ["n", "size", "filesize", "detspid", "pid", "mem", "reds", "msglen"]),
    [flog(I) || I <- ets:tab2list(log_pids)].
flog({Dets,Pid}) -> 
    case dets:info(Dets) of
        [_, _, {size, Size}, {file_size, FileSize} | _] ->
            DetsPid = dets_server:get_pid(Dets),
            Pid = whereis(Dets),
            Mem = case process_info(Pid, memory) of
                {_, V1} -> round(V1 / 1024);
                _ -> 0
            end,
            Reds = case process_info(Pid, reductions) of
                {_, V2} -> round(V2 / 1000);
                _ -> 0
            end,
            MsgLen = case process_info(Pid, message_queue_len) of
                {_, V4} -> V4;
                _ -> 0
            end,
            ?P("~50w ~12w ~12w ~12w ~12w ~12w ~12w ~12w~n", [Dets, Size, FileSize, DetsPid, Pid, Mem, Reds, MsgLen]);
        _ -> ok 
    end.

%% @doc 显示公会相关信息
guild() -> guild(lev).
guild(SortKeys) -> guild(SortKeys, 1000).
guild(lev, Len) -> guild([6, 5], Len);
guild(mem, Len) -> guild([9, 8], Len);
guild(reds, Len) -> guild([8, 9], Len);
guild(queue, Len) -> guild([9, 10], Len);
guild(SortKeys = [_ | _], Len) ->
    case ets:info(guild_list, size) of 
        undefined -> skip;
        Size ->
            ?P("已启动的公会总数: ~w~n", [Size]),
            ?P("---------------------------------------------------------------------------------------------------------~n"),
            ?P("~10s ~15ts ~20ts ~20ts ~12ts ~12ts ~12ts ~12ts ~12ts ~12ts~n", ["gid", "srvid", "name", "head_name", "lev", "num", "pid", "Pmem(kb)", "Preds(k)", "Pmsg"]),
            F1 = fun(#guild{id = {Gid, GSrvId}, pid = Pid, name = GName, leader_name = HeadName, lev = GLev, members_num = Num}, L) ->
                    Mem = case process_info(Pid, memory) of
                        {_, V1} -> round(V1 / 1024);
                        _ -> 0
                    end,
                    Reds = case process_info(Pid, reductions) of
                        {_, V2} -> round(V2 / 1000);
                        _ -> 0
                    end,
                    MsgLen = case process_info(Pid, message_queue_len) of
                        {_, V4} -> V4;
                        _ -> 0
                    end,
                    [{Gid, GSrvId, GName, HeadName, GLev, Num, Pid, Mem, Reds, MsgLen} | L]
            end,
            F2 = fun(H) ->
                    ?P("~10w ~15ts ~20ts ~20ts ~12w ~12w ~12w ~12w ~12w ~12w~n", tuple_to_list(H))
            end,
            L1 = ets:foldl(F1, [], guild_list),
            L2 = util:keys_sort(SortKeys, L1),
            L3 = lists:sublist(L2, Len),
            lists:map(F2, L3),
            ok 
    end.

%% @doc 统计单位
unit() ->
    case ets:info(unit_info, size) of
        undefined ->
            ?P("单位管理器未启动~n");
        N ->
            ?P("单位总数: ~w~n", [N]),
            ?P("---------------------------------------------------------------------------------------------------------~n"),
            F = fun(#unit{base_id = BaseId, pos = #pos{map_bid = MapId}}, L1) ->
                    case lists:keyfind(MapId, 1, L1) of
                        {MapId, Num, UnitL} -> 
                            NewUnitL = case lists:keyfind(BaseId, 1, UnitL) of
                                {_, V} -> lists:keyreplace(BaseId, 1, UnitL, {BaseId, V + 1});
                                _ -> [{BaseId, 1} | UnitL]
                            end,
                            lists:keyreplace(MapId, 1, L1, {MapId, Num + 1, NewUnitL});
                        _ -> [{MapId, 1, [{BaseId, 1}]} | L1]
                    end
            end,
            L = ets:foldl(F, [], unit_info),
            ?P("地图总数: ~w~n", [length(L)]),
            ?P("~20ts ~20ts ~120ts~n", ["Map BaseId", "Unit Num", "UnitL"]),
            F1 = fun({MapId, Num, UnitL}) ->
                    ?P("~20w ~20w ~120w~n", [MapId, Num, UnitL])
            end,
            lists:map(F1, L)
    end,
    ok.

%% @doc 统计单位
unit(MapBaseId) ->
    case ets:info(unit_info, size) of
        undefined ->
            ?P("单位管理器未启动~n");
        N ->
            ?P("单位总数: ~w~n", [N]),
            ?P("---------------------------------------------------------------------------------------------------------~n"),
            F = fun(#unit{base_id = BaseId, pos = #pos{map_id = MapId, map_bid = MapBaseId1}}, L1) when MapBaseId =:= MapBaseId1 ->
                    case lists:keyfind(MapId, 1, L1) of
                        {MapId, Num, UnitL} -> 
                            NewUnitL = case lists:keyfind(BaseId, 1, UnitL) of
                                {_, V} -> lists:keyreplace(BaseId, 1, UnitL, {BaseId, V + 1});
                                _ -> [{BaseId, 1} | UnitL]
                            end,
                            lists:keyreplace(MapId, 1, L1, {MapId, Num + 1, NewUnitL});
                        _ -> [{MapId, 1, [{BaseId, 1}]} | L1]
                    end;
                (_, L1) ->
                    L1
            end,
            L = ets:foldl(F, [], unit_info),
            ?P("地图总数: ~w~n", [length(L)]),
            ?P("~20ts ~20ts ~120ts~n", ["Map Id", "Unit Num", "UnitL"]),
            F1 = fun({MapId, Num, UnitL}) ->
                    ?P("~20w ~20w ~120w~n", [MapId, Num, UnitL])
            end,
            lists:map(F1, L)
    end,
    ok.

%% @doc 显示地图相关信息
map() ->
    case ets:info(map_info, size) of
        undefined ->
            ?P("地图管理器未启动~n");
        N ->
            ?P("已启动的地图总数: ~w~n", [N]),
            ?P("---------------------------------------------------------------------------------------------------------~n"),
            ?P("~10s ~10s ~15s ~10s ~100s ~20s~n", ["Map Id", "Base Id", "Pid", "Role Number", "Grid Info", "Name"]),
            F = fun(#map{id = Id, base_id = BaseId, name = Name, pid = Pid, num = Num, grid_info = GridInfo}, _) ->
                    ?P("~10w ~10w ~15w ~10w ~100w ~20ts~n", [Id, BaseId, Pid, Num, GridInfo, Name])
            end,
            ets:foldl(F, 0, map_info)
    end,
    ok.

%% @doc 显示地图相关信息
count_map() ->
    case ets:info(map_info, size) of
        undefined ->
            ?P("地图管理器未启动~n");
        N ->
            ?P("已启动的地图总数: ~w~n", [N]),

            ?P("---------------------------------------------------------------------------------------------------------~n"),
            F = fun(#map{base_id = BaseId, name = Name, num = Num}, L1) ->
                    case lists:keyfind(BaseId, 1, L1) of
                        {BaseId, Name, RoleNum, V} -> lists:keyreplace(BaseId, 1, L1, {BaseId, Name, Num + RoleNum, V + 1});
                        _ -> [{BaseId, Name, Num, 1} | L1]
                    end
            end,
            L = ets:foldl(F, [], map_info),
            ?P("~20s ~20s ~20s ~20s~n", ["Base Id", "Num", "Role Number", "Name"]),
            F1 = fun({BaseId, Name, RoleNum, MapNum}) ->

                    ?P("~20w ~20w ~20w ~50ts~n", [BaseId, MapNum, RoleNum, Name])
            end,
            L1 = lists:keysort(1, L),
            lists:map(F1, L1)
    end,
    ok.

%% @doc 显示地图角色人数相关信息
map_roles() ->
    map_roles(1).
map_roles(Min) ->
    case ets:info(map_info, size) of
        undefined ->
            ?P("地图管理器未启动~n");
        N ->
            ?P("已启动的地图总数: ~w~n", [N]),
            ?P("---------------------------------------------------------------------------------------------------------~n"),
            ?P("~10s ~10s ~15s ~10s ~100s ~20ts~n", ["Map Id", "Base Id", "Pid", "Role Number", "Grid Info", "Name"]),
            F = fun(#map{id = Id, base_id = BaseId, name = Name, pid = Pid, grid_info = GridInfo, num = Num}, _) when (Num >= Min andalso Min > 0) orelse (Min =:= 0 andalso Num =:= 0) ->
                    ?P("~10w ~10w ~15w ~10w ~100w ~20ts~n", [Id, BaseId, Pid, Num, GridInfo, Name]);
                (_, _) -> skip
            end,
            ets:foldl(F, 0, map_info)
    end,
    ok.

%% 查看日志系统状态
log() ->
    L = sup_db_buffer:db_buffer_list(zone),
    ?P("已启动的日志系统: ~w~n", [length(L)]),
    ?P("~30ts ~10ts ~12ts ~12ts ~12ts ~12ts ~12ts ~12ts ~12ts~n", ["name", "pid", "mode", "interval", "number", "len", "msg_len", "Pmem(kb)", "Preds(k)"]),
    F1 = fun(Name) ->
            Pid = whereis(Name),
            State = sys:get_state(Pid),
            Mode = element(3, State),
            Int = element(4, State),
            Len = element(8, State),
            Number = element(5, State),
            Mem = case process_info(Pid, memory) of
                {_, V1} -> round(V1 / 1024);
                _ -> 0
            end,
            Reds = case process_info(Pid, reductions) of
                {_, V2} -> round(V2 / 1000);
                _ -> 0
            end,
            MsgLen = case process_info(Pid, message_queue_len) of
                {_, V4} -> V4;
                _ -> 0
            end,
            {Name, Pid, Mode, Int, Number, Len, MsgLen, Mem, Reds}
    end,
    F2 = fun(H) ->
            ?P("~30w ~10w ~12w ~12w ~12w ~12w ~12w ~12w ~12w~n", tuple_to_list(H))
    end,
    L1 = [F1(Name) || {Name, _} <- L],
    L2 = util:keys_sort([6, 7, 8], L1),
    lists:map(F2, L2),
    ok.

%% @doc 统计连接进程协议号
count_proto(Pid) when is_list(Pid) ->
    count_proto(list_to_pid(Pid));
count_proto(Pid) when is_pid(Pid) ->
    {_, L} = erlang:process_info(Pid, messages),
    List = lists:foldl(
        fun({send_data, <<_:32, Proto:16, _/binary>>}, L1) ->
                case lists:keyfind(Proto, 1, L1) of
                    {Proto, N} -> lists:keyreplace(Proto, 1, L1, {Proto, N + 1});
                    _ -> [{Proto, 1} | L1]
                end;
            (_, L1) ->
                L1
        end,
        [],
        L
    ),
    ?P("~20ts ~20ts~n", ["Proto Code", "Num"]),
    Fun = fun({Code, Num}) ->
            ?P("~20w ~20w~n", [Code, Num])
    end,
    lists:map(Fun, List),
    ok.

%% @doc 统计各信息量
count_info(Pid) when is_list(Pid) ->
    count_info(list_to_pid(Pid));
count_info(Pid) when is_pid(Pid) ->
    {_, L} = erlang:process_info(Pid, messages),
    List = lists:foldl(
        fun(Info, L1) when is_tuple(Info) ->
                Head = element(1, Info),
                case lists:keyfind(Head, 1, L1) of
                    {Head, N} -> lists:keyreplace(Head, 1, L1, {Head, N + 1});
                    _ -> [{Head, 1} | L1]
                end;
            (_, L1) ->
                L1
        end,
        [],
        L
    ),
    ?P("~150ts ~20ts~n", ["Info head", "Num"]),
    Fun = fun({Code, Num}) ->
            ?P("~150w ~20w~n", [Code, Num])
    end,
    lists:map(Fun, List),
    ok.

%% @doc 统计各等级在线人数
lev_roles() ->
    case ets:info(role_online, size) of
        undefined ->
            ?P("role_query模块未启动~n");
        N ->
            Fun = fun(#role_online{lev = Lev, pid = Pid}, L1) ->
                    Mem = case process_info(Pid, memory) of
                        {_, V1} -> V1 / 1024;
                        _ -> 0
                    end,
                    Reds = case process_info(Pid, reductions) of
                        {_, V2} -> round(V2 / 1000);
                        _ -> 0
                    end,
                    case lists:keyfind(Lev, 1, L1) of 
                        false ->
                            [{Lev, 1, Mem, Reds} | L1];
                        {Lev, N1, TotalMem, TotalReds} ->
                            lists:keyreplace(Lev, 1, L1, {Lev, N1 + 1, Mem + TotalMem, Reds + TotalReds})
                    end
            end,
            List = ets:foldl(Fun, [], role_online),
            ?P("总人数：~w~n", [N]),
            ?P("~10s ~20s ~20s ~20s~n", ["Lev", "Num", "AvgMem", "AvgReds"]),
            F = fun({Lev, Num, TotalMem, TotalReds}) ->
                    ?P("~10w ~20w ~20w ~20w~n", [Lev, Num, round(TotalMem) div Num, TotalReds div Num])
            end,
            List1 = lists:keysort(1, List),
            lists:map(F, List1),
            ok
    end.

%% @doc 显示在线角色列表(默认按等级排序，可按mem, queue, reds, lev, send_cnt, recv_cnt排序显示)
roles() -> roles(recv_cnt, 30).
roles(Num) when is_integer(Num) orelse Num =:= all -> roles(recv_cnt, Num);
roles(SortType) -> roles(SortType, 30).
roles(Sort, Num) ->
    case ets:info(role_online, size) of
        undefined ->
            ?P("role_query模块未启动~n");
        N ->
            ?P("--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------~n"),
            ?P("~14s ~14s ~10s ~10s ~7s ~7s ~7s ~6s ~7s ~7s ~7s ~7s ~18s ~20s ~12s ~10s~n", ["RolePid", "ConnPid", "Rid", "SrvId", "Lev", "Mem(kb)", "Reds(k)", "MsgLen", "RecvAvg", "RecvCnt", "SendAvg", "SendCnt", "Account", "Name", "Channel", "MaxDunId"]),
            F = fun(#role_online{pid = Pid, id = {Rid, SrvId}, account = Acc, name = Name, lev = Lev, conn_pid = ConnPid, socket = Socket, channel = Channel, max_dun_id = MaxDunId}, {L, TotalMem}) ->
                    {RecvAvg, RecvCnt, SendAvg, SendCnt} = case catch inet:getstat(Socket, [recv_avg, recv_cnt, send_avg, send_cnt]) of
                        {ok, [{_, Ra}, {_, Rc}, {_, Sa}, {_, Sc}]} -> {Ra, Rc, Sa, Sc};
                        _ -> {0, 0, 0, 0}
                    end,
                    Mem = case process_info(Pid, memory) of
                        {_, V1} -> V1 / 1024;
                        _ -> 0
                    end,
                    Reds = case process_info(Pid, reductions) of
                        {_, V2} -> round(V2 / 1000);
                        _ -> 0
                    end,
                    MsgLen = case process_info(Pid, message_queue_len) of
                        {_, V4} -> V4;
                        _ -> 0
                    end,
                    {[[Pid, ConnPid, Rid, SrvId, Lev, round(Mem), Reds, MsgLen, RecvAvg, RecvCnt, SendAvg, SendCnt, Acc, Name, Channel, MaxDunId] | L], TotalMem + Mem}
            end,
            {L, TotalMemory} = ets:foldl(F, {[], 0}, role_online),
            Nl = case Sort of
                mem -> lists:sort(fun role_sort_mem/2, L);
                reds -> lists:sort(fun role_sort_reds/2, L);
                lev -> lists:sort(fun role_sort_lev/2, L);
                send_cnt -> lists:sort(fun role_sort_send_cnt/2, L);
                recv_cnt -> lists:sort(fun role_sort_recv_cnt/2, L);
                _ -> lists:sort(fun role_sort_queue/2, L)
            end,
            N1 = case is_integer(Num) of true -> Num; _ -> N end,
            print_role(Nl, N1),
            ?P("--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------~n"),
            ?P("时间: ~w 在线角色总数: ~w 占用内存总数: ~w(mb) 可排序字段: mem, queue, reds, lev, send_cnt, recv_cnt~n", [erlang:localtime(), N, round(TotalMemory / 1024)])
    end.
role_sort_lev([_, _, _, _, A | _], [_, _, _, _, B | _]) when A =< B -> false;
role_sort_lev(_, _) -> true.
role_sort_mem([_, _, _, _, _, A | _], [_, _, _, _, _, B | _]) when A =< B -> false;
role_sort_mem(_, _) -> true.
role_sort_reds([_, _, _, _, _, _, A | _], [_, _, _, _, _, _, B | _]) when A =< B -> false;
role_sort_reds(_, _) -> true.
role_sort_queue([_, _, _, _, _, _, _, A | _], [_, _, _, _, _, _, _, B | _]) when A =< B -> false;
role_sort_queue(_, _) -> true.
role_sort_recv_cnt([_, _, _, _, _, _, _, _, _, A | _], [_, _, _, _, _, _, _, _, _, B | _]) when A =< B -> false;
role_sort_recv_cnt(_, _) -> true.
role_sort_send_cnt([_, _, _, _, _, _, _, _, _, _, _, A | _], [_, _, _, _, _, _, _, _, _, _, _, B | _]) when A =< B -> false;
role_sort_send_cnt(_, _) -> true.
print_role([], _N) -> ok;
print_role(_, 0) -> ok;
print_role([H | T], N) ->
    ?P("~14w ~14w ~10w ~10s ~7w ~7w ~7w ~6w ~7w ~7w ~7w ~7w ~18ts ~20ts ~12ts ~10w~n", H),
    print_role(T, N - 1).

%% @doc 返回当前节点中占用资源最多的N个进程列表，可从第Start条开始显示Len条数据.
%% <ul>
%%     <li>mem 返回当前节点中内存占用前N的进程</li>
%%     <li>queue 返回当前节点中消息队列长度前N的进程</li>
%%     <li>reds 返回当前节点中reductions值前N的进程</li>
%% </ul>
-spec top(Type, Start, Len) -> ProcList when
    Type :: mem | queue | reds,
    Start :: pos_integer(),
    Len :: pos_integer(),
    ProcList :: list().
top(mem, Start, Len) ->
    do_top(memory, Start, Len);
top(queue, Start, Len) ->
    do_top(message_queue_len, Start, Len);
top(reds, Start, Len) ->
    do_top(reductions, Start, Len);
top(heap, Start, Len) ->
    do_top(total_heap_size, Start, Len).

%% @doc 导出指定的信息到文件中
%% <ul>
%% <li> info: 导出系统状态信息到文件中</li>
%% <li> procs: 导出所有进程的详细信息到文件中</li>
%% <li> ip: 导出接入过系统的所有IP信息到文件中</li>
%% </ul>
-spec dump(info | procs | ip) -> ok | {error, term()}.
dump(info) ->
    case file:write_file("./system_info.txt", erlang:system_info(info)) of
        ok ->
            ?P("> 系统状态信息已经导出到文件:./system_info.txt~n");
        Err -> Err
    end;
dump(procs) ->
    case file:write_file(sys_env:get(root) ++ "/procs.txt", erlang:system_info(procs)) of
        ok ->
            ?P("> 所有进程的详细信息已经导出到文件:./procs.txt~n");
        Err -> Err
    end;
dump(ip) ->
    L =lists:sort(fun sort_conn_times/2, ets:tab2list(ip_mgr)),
    Nl = [
        io_lib:format("~18w ~12w ~12w ~12w~n", [Ip, C, Mc, Ct])
        || #ip_info{ip = Ip, connected = C, max_conn = Mc, conn_times = Ct}
        <- L
    ],
    Thead = io_lib:format("~18ts ~12ts ~12ts ~12ts~n", ["IP addr", "connected", "max_conn", "conn_times"]),
    case file:write_file("ip_info.txt", [Thead | Nl]) of
        ok ->
            ?P("> 当前IP信息已经导出到文件:./ip_info.txt~n");
        Err -> Err
    end.

%% @doc 导出排序后的所有进程信息到文件中
dump(top, Type) ->
    File = lists:concat([sys_env:get(root), "/top_", Type, ".txt"]),
    case file:open(File, [write]) of
        {ok, F} ->
            io:format(F, "~20ts ~12ts ~12ts ~12ts ~12ts ~24ts ~36ts ~36ts~n", ["Pid", "memory(kb)", "reds(k)", "msg_len", "t_heap_size", "registered_name", "initial_call", "last_calls"]),
            Fun = fun(I, _) ->
                    io:format(F, "~20w ~12w ~12w ~12w ~12w ~24w ~36w ~36w~n", I),
                    ok
            end,
            lists:foldl(Fun, ignore, lists:reverse(top(Type, 1, 10000))),
            file:close(F),
            ?P("> 排序后的进程信息已经导出到文件:./top_~ts.txt~n", [Type]);
        Err -> Err
    end;

%% 导出指定进程的详细信息到文件
dump(proc, P) when is_atom(P) -> dump(proc, whereis(P));
dump(proc, P) when is_list(P) -> dump(proc, list_to_pid(P));
dump(proc, P) when is_pid(P) -> 
    N = lists:reverse(tl(lists:reverse(tl(pid_to_list(P))))),
    F = lists:concat([sys_env:get(root), "/proc_", N, ".txt"]),
    case file:write_file(F, io_lib:format("~p", [erlang:process_info(P)])) of
        ok ->
            ?P("> 进程~w的详细信息已经导出到文件:./proc_~ts.txt~n", [P, N]);
        Err -> Err
    end;
dump(state, P) when is_pid(P) -> 
    F = lists:concat([sys_env:get(root), "/proc_state.txt"]),
    file:write_file(F, io_lib:format("~p", [sys:get_state(P)])).

%% @doc 开始对当前进程执行eprof分析程序
-spec eprof_start() -> ok.
eprof_start() -> eprof_start(pid, [self()]).

%% @doc 开始执行eprof分析程序
%% <ul>
%%      <li>pid 对指定的进程ID列表执行分析</li>
%%      <li>role 对指定的角色进程执行分析，Id格式为{Rid, SrvId}</li>
%% </ul>
-spec eprof_start(T, Id) -> ok when
    T :: pid | role | map,
    Id :: PidList | RoleId | MapId,
    PidList :: list(),
    RoleId :: {pos_integer(), bitstring()},
    MapId :: pos_integer().
eprof_start(pid, Pids) ->
    case eprof:start_profiling(Pids) of
        profiling -> ?INFO("eprof启动成功");
        E -> ?INFO("eprof启动失败: ~w", [E])
    end;
eprof_start(role, {Rid, SrvId}) ->
    case role_query:attr(by_id, Rid, SrvId, [#role.pid, #role.link]) of
        {ok, [Pid, #link{conn_pid = ConnPid}]} -> eprof_start(pid, [Pid, ConnPid]);
        _ -> ?INFO("角色[Rid:~w SrvId:~ts]不在线", [Rid, SrvId])
    end.

cprof() ->
    cprof(mod).
cprof(Mod) ->
    cprof(Mod, 10000).
cprof(mod, T) ->
    cprof:start(),
    util:sleep(T),
    Ret = cprof:analyse(),
    cprof:stop(),
    Ret;
cprof(f, T) ->
    {_, L} = cprof(mod, T),
    Fun = fun({Mod, N, L1}, {L2, L3}) ->
            {[{Mod, N} | L2], L3 ++ L1} 
    end,
    {L4, L5} = lists:foldl(Fun, {[], []}, L),
    {lists:reverse(lists:keysort(2, L4)), lists:reverse(lists:keysort(2, L5))}.

%% @doc 停止eprof并输出分析结果到指eprof_analyze.log文件中
-spec eprof_stop() -> ok.
eprof_stop() -> eprof_stop("eprof_analyze").

%% @doc 停止eprof并输出分析结果到指定文件
-spec eprof_stop(string()) -> ok.
eprof_stop(FileName) ->
    File = FileName ++ ".txt",
    eprof:stop_profiling(),
    eprof:log(File),
    eprof:analyze(total),
    ?INFO("eprof分析结果已经输出到了:~ts", [File]).

%% @doc 显示资源占最多的进程列表
%% 参数说明见{@link adm:top/1}
-spec ptop(atom()) -> ok.
ptop(Type) -> ptop(Type, 1, 30).

%% @doc 格式化输出资源占最多的进程列表
%% 参数说明见{@link top/3}
-spec ptop(atom(), pos_integer(), pos_integer()) -> ok.
ptop(Type, Start, Len) ->
    L = lists:reverse(top(Type, Start, Len)), 
    case L of 
	[[Pid | _] | _] when is_pid(Pid) -> put(last_pid, Pid);
	_ -> skip 
    end,
    util:cn(
        "~20ts ~12ts ~12ts ~12ts ~12ts ~48ts ~36ts ~36ts~n"
        , ["Pid", "memory(kb)", "reds(k)", "msg_len", "t_heap_size", "registered_name", "initial_call", "last_calls"]
    ),
    print_top(L).

%% @doc 协议信息解析
-spec unpack(binary() | list()) -> tuple().
unpack(L) when is_list(L) ->
    do_unpack(lists:flatten(L), []);
unpack(L) when is_binary(L) ->
    do_unpack([L], []).

do_unpack([], Data) -> lists:reverse(Data);
do_unpack([Bin | T], Data) ->
    D = unpack_bin(Bin),
    do_unpack(T, [D | Data]).

unpack_bin(Bin) ->
    <<Len:32, Code:16, Bin1/binary>> = Bin,
    case mapping:parser_mod(Code) of
        {ok, Parser} -> 
            case catch Parser:unpack(Code, cli, Bin1) of
                {ok, Data} -> {Len, Code, Data, Bin1};
                _ -> 
                    case catch Parser:unpack(Code, srv, Bin1) of
                        {ok, Data} -> {Len, Code, Data, Bin1};
                        _ -> false
                    end 
            end;
        _ -> false
    end.

unpack(Code, Bin) ->
    case mapping:parser_mod(Code) of
        {ok, Parser} ->
            case catch Parser:unpack(Code, srv, Bin) of
                {ok, Data} -> {Code, Data};
                _ -> 
                    case catch Parser:unpack(Code, cli, Bin) of
                        {ok, Data} -> {Code, Data};
                        _ -> false 
                    end
            end;
        _ -> false
    end.

%% ----------------------------------------------------
%% 内部处理
%% ----------------------------------------------------

init([]) ->
    ?INFO("[~w] 正在启动...", [?MODULE]),
    State = #state{},
    self() ! snapshoot,
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(snapshoot, State) ->
    case get(snapshoot) of
        true ->
            ?INFO("正在输出系统状态快照信息:"),
            ptop(mem),
            ptop(queue),
            i();
        _ -> 
            skip
    end,
    %% 10秒后进行下次快照
    erlang:send_after(10000, self(), snapshoot),
    {noreply, State};

handle_info(auto, State) ->
    put(snapshoot, get(snapshoot) =/= true),
    {noreply, State};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% ----------------------------------------------------
%% 私有函数
%% ----------------------------------------------------

%% 格式化打印top信息
print_top([]) -> ok;
print_top([H | T]) ->
    io:format("~20w ~12w ~12w ~12w ~12w ~48w ~36w ~36w~n", H),
    print_top(T).

%% 处理top信息
do_top(Type, Start, Len) when Start > 0, Len > 0 ->
    L = do_top1(Type, erlang:processes(), []),
    NL = lists:sublist(L, Len),
    top_detail(NL, []).
do_top1(_Type, [], L) ->
    lists:sort(fun top_sort/2, L);
do_top1(Type, [P | Pids], L) ->
    NL = case process_info(P, Type) of
        {_, V} -> [{P, V} | L];
        _ -> L
    end,
    do_top1(Type, Pids, NL).
top_detail([], L) -> L;
top_detail([{P, _} | T], L) ->
    %% W = erlang:system_info(wordsize),
    Mem = case process_info(P, memory) of
        {_, V1} -> trunc(V1 / 1024);
        _ -> undefined
    end,
    Reds = case process_info(P, reductions) of
        {_, V2} -> trunc(V2 / 1000);
        _ -> undefined
    end,
    InitCall = case process_info(P, initial_call) of
        {_, V3} -> V3;
        _ -> undefined
    end,
    MsgLen = case process_info(P, message_queue_len) of
        {_, V4} -> V4;
        _ -> undefined
    end,
    RegName = case process_info(P, registered_name) of
        {_, V5} -> V5;
        _ -> undefined
    end,
    LastCalls = case process_info(P, last_calls) of
        {_, V6} -> V6;
        _ -> undefined
    end,
    TotalHeapSize = case process_info(P, total_heap_size) of
        {_, V7} -> V7;
        _ -> undefined
    end,
    top_detail(T, [[P, Mem, Reds, MsgLen, TotalHeapSize, RegName, InitCall, LastCalls] | L]).
top_sort({_, A}, {_, B}) when A =< B -> false;
top_sort(_, _) -> true.

%% 排序总连接次数
sort_conn_times(#ip_info{conn_times = C1}, #ip_info{conn_times = C2}) when C1 =< C2 -> false;
sort_conn_times(_, _) -> true.

%% 代码检查
xrefr() ->
    Result = xref_runner:check(),
    util:cn(
"================================================================================================================
===============================================分析结果==========================================================
|                 检查类型 |                            文件路径 |  行数 |                                 Mfa|~n"
    ),
    lists:foreach(fun(#xrefr_warn{check = CheckMod, filename = FileName,  line = Line, source = Source}) ->
                io:format("|~25w | ~35ts | ~5w | ~50ts|~n", [CheckMod, FileName, Line, util:to_list(Source)])
        end, Result),
    util:cn("总数量:~w", [length(Result)]),
    ok.

%% @doc   A Flame Graph profiler for Erlang
%% 1.执行eflame 生成出log_eflame.log.out文件
%% 2.执行tools下面的flamegraph.pl,这个需要安装perl
%%   ./flamegraph.pl log_eflame.log.out > graph.svg
%% 3.用浏览器打开graph.svg查看
-spec eflame([pid()], MilliSecond::integer()) -> any().

eflame(PidList, TimeOut) ->
    File = "./log_eflame.log",
    eflame2:write_trace(global_and_local_calls, File, PidList, TimeOut),
    eflame2:format_trace(File).
