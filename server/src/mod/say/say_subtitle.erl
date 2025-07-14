%%----------------------------------------------------
%   弹幕
%% 
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(say_subtitle).
-behaviour(gen_server).
-export([
    get_info/1
    ,enter/3
    ,leave/1
    ,leave_peak/1
    ,send/3
    ,clear/1
    ,del_by_word/1
]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {}).
-include("common.hrl").
-include("role.hrl").
-include("say.hrl").
-include("link.hrl").
-include("gain.hrl").
-include("log.hrl").
-include("trigger.hrl").

%% @doc 获取指定类型弹幕信息
-spec get_info(integer()) -> tuple().
get_info(Type) -> call({get, Type}).

%% @doc 进入弹幕状态
-spec enter(#role{}, Type::integer(), IsPush::0..1) -> ok.
enter(Role = #role{pid = RolePid, link = #link{conn_pid = ConnPid}}, Type, IsPush) ->
    case subtitle_data:get(Type) of 
        #{is_cross := 2} when IsPush =:= ?true ->
            MainId = arena_peak_champion:get_main_id(Role),
            cluster_lib:cast(MainId, ets, insert, [say_subtitle_role, #say_subtitle_role{pid = RolePid, conn_pid = ConnPid, type = Type}]),
            case cluster_lib:cast(MainId, ?MODULE, info, [{push_list, ConnPid, Type}]) of
                {error, _} -> info({push_list, ConnPid, Type});
                _ -> skip 
            end;
        #{is_cross := 2} ->
            MainId = arena_peak_champion:get_main_id(Role),
            cluster_lib:cast(MainId, ets, insert, [say_subtitle_role, #say_subtitle_role{pid = RolePid, conn_pid = ConnPid, type = Type}]);
        #{is_cross := 1} when IsPush =:= ?true ->
            ets:insert(say_subtitle_role, #say_subtitle_role{pid = RolePid, conn_pid = ConnPid, type = Type}),
            case cluster_lib:cast(center, ?MODULE, info, [{push_list, ConnPid, Type}]) of
                {error, _} -> info({push_list, ConnPid, Type});
                _ -> skip
            end;
        #{} when IsPush =:= ?true -> 
            ets:insert(say_subtitle_role, #say_subtitle_role{pid = RolePid, conn_pid = ConnPid, type = Type}),
            info({push_list, ConnPid, Type});
        #{} -> 
            ets:insert(say_subtitle_role, #say_subtitle_role{pid = RolePid, conn_pid = ConnPid, type = Type});
        _ -> skip 
    end,
    ok.

%% @doc 退出弹幕状态
-spec leave(#role{}) -> ok.
leave(#role{pid = RolePid}) -> 
    ets:delete(say_subtitle_role, RolePid),
    ok.
leave_peak(Role = #role{pid = RolePid}) ->
    MainId = arena_peak_champion:get_main_id(Role),
    cluster_lib:cast(MainId, ets, delete, [say_subtitle_role, RolePid]),
    ok.

%% @doc 发送弹幕
-spec send(#role{}, Type::integer(), Msg::bitstring()) -> {false, bitstring()} | ok.
send(#role{lev = Lev}, _Type, _Msg) when Lev < 10 ->
    {false, ?T("等级不足10级")};
send(Role = #role{id = RoleId, name = Name}, Type, Msg) ->
    case role_misc:check_cd(say_subtitle, 10000) of 
        true ->
            Len = string_util:utf8_len(Msg),
            case subtitle_data:get(Type) of 
                #{msg_len := MsgMaxLen} when Len > MsgMaxLen + 20 ->
                    {false, ?T("数据字数超出限制")};
                #{loss := Loss, save_len := SaveLen, name := SubTitleName, is_cross := IsCross} ->
                    GL = format:val_to_loss(Loss, subtitle_send),
                    case role_gain:do(Role, GL) of 
                        {false, #loss{msg = Reason}} ->
                            {false, Reason};
                        {ok, Role1} ->
                            Now = date:unixtime(),
                            {NewMsg, KeyWords} = keyword:filter_return_keyword(Msg),
                            SayMsg = #say_subtitle_msg{role_id = RoleId, name = Name, msg = NewMsg, time = Now},
                            CheckL = [sys_ban, ad, banned, repeak],
                            case say:do_check_speak(CheckL, Role1, #{channel => ?say_channel_subtitle, len => Len, msg => Msg}) of
                                {false, Reason} ->
                                    {false, Reason};
                                {false, Reason, _NRole} ->
                                    {false, Reason};
                                {send_self, _Reason, NRole} -> %% 只回发给自己
                                    ?DEBUG("~ts内容有问题,只显示给自己:~ts", [Role#role.name, Msg]),
                                    sys_conn:pack_send(12733, {Type, [SayMsg]}),
                                    log:log_gain(GL, Role, NRole, ?log_subtitle, util:fbin("弹幕:~w", [Type])),
                                    {ok, NRole};
                                ok ->
                                    log:chat(Role, ?say_channel_subtitle, SubTitleName, Msg, KeyWords),
                                    log:log_gain(GL, Role, Role1, ?log_subtitle, util:fbin("弹幕:~w", [Type])),
                                    case IsCross of
                                        2 ->
                                            MainId = arena_peak_champion:get_main_id(Role),
                                            say:speak(Role, #{from => sys, channel => ?say_channel_cross, len => 0, msg => NewMsg}),
                                            cluster_lib:cast(MainId, ?MODULE, info, [{send, Type, SaveLen, SayMsg}]);
                                        ?true ->
                                            say:speak(Role, #{from => sys, channel => ?say_channel_cross, len => 0, msg => NewMsg}),
                                            cluster_lib:cast(center, ?MODULE, info, [{send, Type, SaveLen, SayMsg}]);
                                        _ ->
                                            info({send, Type, SaveLen, SayMsg}),
                                            say:speak(Role, #{from => sys, channel => ?say_channel_world, len => 0, msg => NewMsg})
                                    end,
                                    case Type == 102 of
                                        true ->
                                            NRole2 = role_trigger:fire(#evt_cluster_champion_sub_count{}, Role1),
                                            {ok, NRole2};
                                        _ ->
                                            {ok, Role1}
                                    end
                            end
                    end;
                _ ->
                    {false, ?T("不存在的弹幕类型")}
            end;
        _ ->
            {false, ?T("说话太快")}
    end.

%% @doc 清除指定类型信息
-spec clear(integer() | [integer()] | all) -> ok.
clear(Types) -> info({clear, Types}).

%% @doc 删除信息中包含有指定类型的
-spec del_by_word(bitstring()|string()) -> ok.
del_by_word(Word) when is_binary(Word) ->
    del_by_word(unicode:characters_to_list(Word));
del_by_word(Word) ->
    info({del_by_word, Word}).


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
    ets:new(say_subtitle_role, [set, public, named_table, {keypos, #say_subtitle_role.pid}]),
    dets:open_file(say_subtitle_msg, [{file, "./dets/say_subtitle_msg.dets"}, {keypos, 1}, {type, set}]),
    load(),
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

%% 获取指定类型弹幕
handle_call({get, Type}, _From, State) ->
    {reply, {ok,get({max,Type}),get({list,Type})}, State};

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

%% 推送弹幕信息
handle_info({push_list, ConnPid, Type}, State) ->
    L = util:get({list, Type}, []),
    sys_conn:pack_send(ConnPid, 12733, {Type, L}),
    {noreply, State};

%% @doc 发送信息
handle_info({send, Type, SaveLen, SayMsg0}, State) ->
    Id = util:get({max,Type}, 1),
    put({max,Type}, Id + 1),
    SayMsg = SayMsg0#say_subtitle_msg{id = Id},
    L = util:get({list, Type}, []),
    L1 = L ++ [SayMsg], 
    NewL = 
    case length(L1) > SaveLen of 
        true -> tl(L1);
        _ -> L1 
    end,
    put({list, Type}, NewL),
    Bin = proto_lib:pack(12733, {Type, [SayMsg]}),
    do_send(Type, Bin),
    save_timer(Type),
    {noreply, State};

%% 清空指定类型
handle_info({clear, Types}, State) ->
    do_clear(Types),
    {noreply, State};

%% @doc 删除指定关键词信息
handle_info({del_by_word, Word}, State) ->
    do_del_by_word(subtitle_data:list(), Word),
    {noreply, State};

%% 保存数据
handle_info({save, Type}, State) ->
    erase({save_timer, Type}),
    do_save(Type),
    {noreply, State};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ?INFO("[~w] 开始关闭", [?MODULE]),
    save(),
    ?INFO("[~w] 关闭完成", [?MODULE]),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% @doc 加载历史弹幕信息
load() ->
    do_load(subtitle_data:list()).
do_load([]) -> ok;
do_load([Type | T]) ->
    L = case dets:lookup(say_subtitle_msg, Type) of 
        [{Type, L1}] ->
            [I || I = #say_subtitle_msg{} <- L1];
        _ ->  []
    end,
    MaxId = lists:max([0 | [Id || #say_subtitle_msg{id = Id} <- L]]) + 1,
    put({list, Type}, L),
    put({max, Type}, MaxId),
    do_load(T).

%% @doc 保存数据
save() ->
    do_save(subtitle_data:list()).
do_save([]) -> ok;
do_save([Type | T]) ->
    do_save(Type),
    do_save(T);
do_save(Type) ->
    dets:insert(say_subtitle_msg, {Type, util:get({list, Type}, [])}).

%% @doc 清空类型信息
do_clear([]) -> ok;
do_clear(all) ->
    do_clear(subtitle_data:list());
do_clear([I | T]) ->
    do_clear(I),
    do_clear(T);
do_clear(Type) ->
    ?INFO("清空弹幕类型:~w", [Type]),
    case get({list, Type}) of 
        [_ | _] -> put({list, Type}, []);
        _ -> skip 
    end.

%% @doc 删除指定类型信息
do_del_by_word([], _Word) -> ok;
do_del_by_word([Type | T], Word) ->
    L = util:get({list, Type}, []),
    NewL = [I || I = #say_subtitle_msg{msg = Msg} <- L, string:str(unicode:characters_to_list(Msg), Word) =:= 0],
    put({list, Type}, NewL),
    do_del_by_word(T, Word).

%% @doc 发送信息
do_send(Type, Bin) when is_integer(Type) ->
    RL = ets:match_object(say_subtitle_role, #say_subtitle_role{type = Type, _ = '_'}),
    do_send(RL, Bin);
do_send([#say_subtitle_role{conn_pid = ConnPid} | T], Bin) ->
    ConnPid ! {send_data, Bin},
    do_send(T, Bin);
do_send(_, _Bin) ->
    ok.

%% @doc 延时保存
save_timer(Type) ->
    case put({save_timer, Type}, ?true) of 
        undefined -> erlang:send_after(3600000, self(), {save, Type});
        _ -> skip 
    end.
