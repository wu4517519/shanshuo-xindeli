%%----------------------------------------------------
%% GM工具 内部系统不能直接调用 
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(gm_tools).
-export([
        info/3
        ,info/4
        ,update_role/3
        ,change_role/3
        ,clean_guide/1
        ,cli_exec/2
        ,cli_exec_file/2
        ,print_cli_exec_ret/0
        ,print_cli_log/0
        ,clean_guild_quit_time/1
        ,parser_combat_replay/1
        ,combat_replay_round/2
        ,copy_acc/2
        ,last_combat_replay/1
        ,formation_partners/2
        ,t/1
    ]).
-include("common.hrl").
-include("role.hrl").
-include("drama.hrl").
-include("guild.hrl").
-include("link.hrl").
-include("combat.hrl").
-include("combat_replay.hrl").

t(Id) ->
    info(Id, do_func, {holy_eqm_lottery, gm_del_2020_3_5, [role]}),
    {ok, Content} = file:read_file("./role_msg.txt"),
    util:cn("log==>~ts", [Content]).

info(Id, Field, Pos, _) ->
    case info(Id, Field, Pos) of 
        {offline, {ok, {_, Data}}} -> Data;
        {offline, {ok, {_, _, Data}}} -> Data;
        {offline, {ok,  Data}} -> Data;
        {_, _, Data} -> Data;
        {_, Data} -> Data;
        Data -> Data 
    end.

%% 打印角色指定字段
info(Id, Field, Pos) when is_integer(Id) ->
    info({Id, sys_lib:srv_id()}, Field, Pos);
info({Id, SrvId}, Field, Loss) when not is_binary(SrvId) ->
    info({Id, util:to_binary(SrvId)}, Field, Loss);
info(Id, loss, Loss) ->
    info(Id, do_func, {role_gain, do, [role, format:val_to_loss(Loss, gm)]});
info(Id, gain, Loss) ->
    info(Id, do_func, {role_gain, do, [role, format:val_to_gain(Loss, gm)]});
info({Id, SrvId}, Field, Pos) ->
    case role_query:pid(by_id, Id, SrvId) of
        {ok, Pid} -> role:apply(sync, Pid, {?MODULE, info, [Field, Pos]});
        _ when Field =/= get andalso Field =/= do_func ->
            case catch role_data:local_fetch(by_id, {Id, SrvId}) of
                {ok, normal, R = #role{}} ->
                    ?INFO("角色不在线"),
                    {offline, info(R, Field, Pos)};
                _ -> not_found_role 
            end;
        _ -> not_online
    end;
info(#role{name = Name}, get, all) ->
    {ok, {Name, get()}};
info(#role{name = Name}, get, keys) ->
    {ok, {Name, [K || {K, _} <- get()]}};
info(#role{name = Name}, get, Pos) ->
    {ok, {Name, get(Pos)}};
info(#role{name = Name}, put, {Key,Val}) ->
    {ok, {Name, put(Key, Val)}};
info(#role{name = Name, p_bag = Bag}, bid, Bid) ->
    {ok, {Name, package:count(by_base_id, Bid, Bag)}};
info(Role = #role{name = Name}, func, {Mod, Fun, Args}) -> %% 执行函数 结果返回不保存
    Fun1 = fun(role) -> Role;
        (A) -> A
    end,
    NewArgs = [Fun1(A) || A <- Args],
    {ok, {Name, catch erlang:apply(Mod, Fun, NewArgs)}};
info(Role = #role{name = Name}, do_func, {Mod, Fun, Args}) -> %% 执行函数 产生新#role{}会保存
    Fun1 = fun(role) -> Role;
        (A) -> A
    end,
    NewArgs = [Fun1(A) || A <- Args],
    ?INFO("角色[~ts]执行函数: ~w:~w:~w", [Name, Mod, Fun, Args]),
    case catch erlang:apply(Mod, Fun, NewArgs) of
        {ok, NRole = #role{}} -> {ok, ok_new_role, NRole};
        NRole = #role{} -> {ok, ok_new_role, NRole};
        {true, NRole = #role{}} -> {ok, ok_new_role, NRole};
        {NRole = #role{}, _} -> {ok, ok_new_role, NRole};
        _Info -> ?INFO("return:~w", [_Info]), {ok, ok}
    end;
info(Role = #role{name = Name}, Field, Pos) ->
    L = ?record_to_tuplelist(role, Role),
    Msg = case lists:keyfind(Field, 1, L) of
        {_, Val} when Pos =:= 0 -> Val;
        {_, Val} -> element(Pos, Val);
        _ -> not_find_field
    end,
    {ok, {Name, Field, Msg}}.

%% 更新角色指定属性数据
update_role(Id, Pos, New) ->
    info(Id, do_func, {?MODULE, change_role, [role, Pos, New]}).

change_role(Role, Pos, New) when is_integer(Pos) ->
    setelement(Pos, Role, New);
change_role(_Role, Key, Val) ->
    put(Key, Val).

%% 清掉指定角色引导
clean_guide(Role = #role{m_drama = MDrama}) ->
    NRole = Role#role{m_drama = MDrama#m_drama{guide_list = []}},
    {ok, NRole};
clean_guide(Id) ->
    info(Id, do_func, {?MODULE, clean_guide, [role]}).

%% 清退帮时间
clean_guild_quit_time(Role = #role{guild_bag = Guild}) ->
    {ok, Role#role{guild_bag = Guild#guild_bag{quit_time = 0}}};
clean_guild_quit_time(Id) ->
    info(Id, do_func, {?MODULE, clean_guild_quit_time, [role]}).

%% @doc 客户端动态代码执行
cli_exec(all, CodeStr) ->
    role_group:pack_send(world, 10391, {?false, CodeStr});
cli_exec(Id, CodeStr) when is_integer(Id) ->
    cli_exec({Id, sys_lib:srv_id()}, CodeStr);
cli_exec(Id, cli_gm_log) ->
    role:pack_send(Id, 10391, {?true, cli_code(cli_log)});
cli_exec(Id, CodeStr) when is_list(CodeStr) ->
    role:pack_send(Id, 10391, {?true, unicode:characters_to_binary(CodeStr)});
cli_exec(Id, CodeStr) ->
    role:pack_send(Id, 10391, {?true, CodeStr}).

%% 客户端执行动态文件
cli_exec_file(Id, File) ->
    case file:read_file(File) of
        {ok, Content} -> cli_exec(Id, Content);
        _ -> file_not_found 
    end.

%% 查看客户端执行结果
print_cli_exec_ret() ->
    {ok, Content} = file:read_file("./cli_exec_ret.txt"),
    util:cn("cli_exec_ret==>~ts", [Content]).

%% 查看客户端输出信息
print_cli_log() ->
    {ok, Content} = file:read_file("./cli_gm_log.txt"),
    util:cn("cli_gm_log==>~ts", [Content]).

cli_code(cli_log) ->
    <<"
    print('send_cli_log_to_srv')
    local pf = print
    local f = function(...) 
        local log = luaTable2Str('cli_gm_log', {...})
        Send(10391, {msg = log})
    end
    print = f
    game_print = f
    return 'do_ok'
    "/utf8>>.

last_combat_replay(Id) ->
    {_, {_, Bin}} = info(Id, get, last_combat_replay),
    Bin.

%% 战斗录像解析
parser_combat_replay(ReplayId) when is_integer(ReplayId) ->
    case combat_replay_mgr:get_replay(ReplayId) of
        none -> none;
        #combat_replay{combat_type = CombatType, combat_plays = CombatPlays} ->
            {CombatType, parser_combat_replay(CombatPlays)} 
    end;
parser_combat_replay(Plays) ->
    <<MateLen:32, MateBin:MateLen/binary, T/binary>> = zlib:uncompress(Plays),
    MateList = proto_lib:unpack_code_mate(MateBin),
    parser_combat_replay_(T, MateList, []).
parser_combat_replay_(<<>>, _MateList, L) ->
    lists:reverse(L);
parser_combat_replay_(<<Len:32, Packet:Len/binary, Plays/binary>>, MateList, L) ->
    <<Cmd:16, _/binary>> = Packet,
    <<_:16, NewPacket/binary>> = proto_lib:repack(Packet, MateList),
    {ok, Data} = proto_200:unpack(Cmd, cli, NewPacket),
    NewData = proto_200:convert_data(Cmd, Data),
    parser_combat_replay_(Plays, MateList, [{Cmd, NewData} | L]).

%% @doc 获取指定回合数据
combat_replay_round(DataL, Round) ->
    [{Cmd, Data} || {Cmd, Data} <- DataL, maps:get(action_count, Data, 0) =:= Round].

%% @doc 账号复制处理
copy_acc(#role{id = Id, pid = Pid, link = Link, account = Account, name = Name, zone_id = ZoneId}, NewId) ->
    case role_query:local_rec(by_id, {NewId, sys_env:get(server_id)}, to_role) of 
        {ok, Role1} ->
            {ok, Role1#role{id = Id, pid = Pid, link = Link, account = Account, name = Name, zone_id = ZoneId}};
        _ ->
            false 
    end.
    
%% 获取指定阵法伙伴
formation_partners(Id, SysType) ->
    info(Id, func,  {formation, get_in_formation_partners, [role, SysType]}, 1).
