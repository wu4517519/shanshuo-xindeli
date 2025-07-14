%%----------------------------------------------------
%  聊天相关RPC
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(say_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("say.hrl").
-include("role_misc.hrl").

%% 聊天框列表
handle(12700, {}, Role) ->
    {ok, Used, Frames} = say_frame:info(Role),
    {reply, {Used, Frames}};

%% 使用聊天框
handle(12701, {BaseId}, Role) ->
    case say_frame:use(Role, BaseId) of
        {ok, NewRole} ->
            notice:alert(NewRole, ?T("设置成功")),
            {ok, NewRole};
        {false, Msg} ->
            notice:alert(Role, Msg),
            {ok}
    end;

%% 激活头像框框
handle(12703, {BaseId}, Role) ->
    role:send_buff_begin(),
    case say_frame:activate(Role, #{base_id => BaseId}) of
        {ok, NewRole} ->
            role:send_buff_flush(),
            notice:alert(NewRole, ?T("成功激活")),
            {ok, NewRole};
        {false, Msg} ->
            role:send_buff_clean(),
            notice:alert(Role, Msg),
            {ok}
    end;

%% 私聊处理
handle(12720, {ToRid, ToSrvId, Len, SayMsg}, Role) ->
    case say:check_ban(Role) of
        {Msg, BannedTime} ->
            sys_conn:pack_send(12772, {Msg, BannedTime}),
            ok;
        _ ->
            case say_private:say(Role, {ToRid, ToSrvId}, Len, SayMsg) of
                {false, Reason} ->
                    {reply, {?false, Reason}};
                {false, Reason, NRole} ->
                    {reply, {?false, Reason}, NRole};
                ok ->
                    ok
            end
    end;

%% 删除角色离线信息
handle(12723, {Rid, SrvId}, #role{id = RoleId}) ->
    say_mgr:info({del_private_offline_msg, RoleId, {Rid, SrvId}}),
    ok;

%% 接收到语音信息
handle(12725, {Voice, Len, Time, Type}, _Role) when byte_size(Voice) =:= Len andalso Len > 1000 andalso Len < 128000 ->
    case say_voice:add(sys_lib:srv_id(), Voice, Time, Type) of
        {ok, SrvId, VoiceId} ->
            {reply, {?true, SrvId, VoiceId, <<>>}};
        {error, Msg} ->
            {reply, {?false, <<>>, 0, Msg}}
    end;
handle(12725, {Voice, Len, Time, Type}, _Role) ->
    ?ERR("==byte_size:~w Len:~w Time:~w Type:~w", [byte_size(Voice), Len, Time, Type]),
    {reply, {?false, <<>>, 0, ?T("语音长度不正常")}};

%% 请求语音缓存信息
handle(12726, {SrvId, VoiceId}, _Role) ->
    case cluster_lib:call(SrvId, say_voice, find, [SrvId, VoiceId]) of
        {ok, Bin} ->
            sys_conn:send(get('@conn_pid'), Bin),
            {ok};
        {ok, Time, Voice, Type} ->
            {reply, {SrvId, VoiceId, Time, Voice, Type}};
        {error, Msg} when is_atom(Msg) ->
            ?ERR("查找语音信息:~s ~w", [SrvId, Msg]),
            {ok};
        {error, Msg} ->
            {reply, {SrvId, VoiceId, 0, Msg, 0}}
    end;

%% @doc 退出巅峰冠军赛弹幕状态
handle(12729, {}, Role) ->
    say_subtitle:leave_peak(Role),
    ok;

%% @doc 请求进入指定弹幕状态
handle(12730, {Type, IsPush}, Role) ->
    say_subtitle:enter(Role, Type, IsPush),
    ok;

%% @doc 退出弹幕状态
handle(12731, {}, Role) ->
    say_subtitle:leave(Role),
    ok;

%% 发送弹幕信息
handle(12732, {Type, Msg}, Role) ->
    role:send_buff_begin(),
    case say_subtitle:send(Role, Type, Msg) of
        {false, Reason} ->
            role:send_buff_clean(),
            {reply, {?false, Reason}};
        {ok, NRole} ->
            role:send_buff_flush(),
            {reply, {?true, <<>>}, NRole}
    end;

%% 说话
handle(12762, {Channel, Len, SayMsg, Sign}, Role) ->
    put(say_speak, true),
    case say:check_ban(Role) of
        {Msg, BannedTime} ->
            sys_conn:pack_send(12772, {Msg, BannedTime}),
            ok;
        _ ->
            case say:speak(Role, #{channel => Channel, len => Len, msg => SayMsg, sign => Sign}) of
                {false, Msg, NewRole} ->
                    {reply, {0, Msg}, NewRole};
                {false, ErrMsg} ->
                    {reply, {0, ErrMsg}};
                ok ->
                    ok
            end
    end;

%% 语音翻译结果分发
handle(12764, {Channel, Id, SayMsg}, Role) ->
    case say:translate(Role, {Channel, Id, SayMsg}) of
        {false, Msg, NewRole} ->
            notice:alert(Msg),
            {ok, NewRole};
        {false, ErrMsg} ->
            notice:alert(ErrMsg),
            {ok};
        _ ->
            {ok}
    end;

%% 记录已读艾特信息
handle(12768, {_Rid, _SrvId, Channel, _Msg}, Role) ->
    say:read_mention(Role, Channel),
    ok;

%% 发起举报
handle(12770, {Rid, SrvId, Type, Content, EvidenceL}, Role) ->
    case report:report(Role, Rid, SrvId, Type, Content, EvidenceL) of
        {ok, NRole} ->
            {reply, {?true, ?T("举报成功")}, NRole};
        {false, Msg} ->
            {reply, {?false, Msg}}
    end;

%% 查看历史消息
handle(12771, TarRoleId = {TargetRid, TargetSrvId}, _Role) ->
    case say:say_history(TarRoleId) of
        #say_history{lists = L} ->
            Fun = fun({Channel, SayMsg}, {Count, Acc}) ->
                    {Count + 1, [{Count, Channel, SayMsg} | Acc]}
                 end,
            {_, CliL} = lists:foldl(Fun, {1, []}, L),
            put(report_target_history, lists:keystore(TarRoleId, 1, util:get(report_target_history, []), {TarRoleId, CliL})),  %% 直接存到字典里，不需要举报时又访问一次
            {reply, {TargetRid, TargetSrvId, CliL}};
        _ ->
            {reply, {TargetRid, TargetSrvId, []}}
    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
