%%----------------------------------------------------
%% 邮件系统
%%
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(mail).
-behaviour(gen_server).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-export([
        start_link/0
        ,add/2
        ,post/1
        ,send/1
        ,send/2
        ,local_send/1
        ,feedback/1
        ,local_send/2
        ,group_send/2
        ,global_send/1
        ,check_gmail/1
        ,to_mail/2
        ,login/1
        ,logout/1
        ,clear/1
        ,check_timeout/1
        ,t/1
        ,to_cli/1
    ]
).
-export([
    ref_gemstone_mail/0
    ,del_mail_by_subject/0
    ,check_del_mail/1
    ,check_send_mail/0
    ,gm_del_shipping_mail/1
    ,gm_del_shipping_mail/0
    ,gm_del_global_mail/0
    ,gm_del_global_mail/1
    ,gm_del_mail/2
]).
-include("common.hrl").
-include("mail.hrl").
-include("role.hrl").
-include("gain.hrl").
-include("item.hrl").
-include("assets.hrl").
-include("log.hrl").
-include("role_online.hrl").
-include("var.hrl").
-include("vip.hrl").
-include("login.hrl").
-include("condition.hrl").
-include("role_misc.hrl").
-include("timer.hrl").
-include("adventure.hrl").
-include_lib("stdlib/include/ms_transform.hrl").
-record(state, {
    }
).

%% @doc gm清除错发的远航活动邮件 可能用不上 2019.8.6
gm_del_shipping_mail() ->
    Ms = ets:fun2ms(fun(Mail = #mail{subject = Subject}) when Subject =:= <<"远航夺宝活动排行奖励"/utf8>> -> Mail end),
    L = dets:select(mailbox, Ms),
    DelList = del_list(),
    Fun = fun(Mail = #mail{sess = Sess, to = ToId}, Acc) ->
        case lists:member(ToId, DelList) of
            true ->
                dets:delete_object(mailbox, Mail),
                [{ToId, Sess} | Acc];
            _ ->
                Acc
        end
          end,
    Dels = lists:foldl(Fun, [], L),
    ?INFO("删除错误邮件~w", [Dels]),
    role_group:apply(world, {?MODULE, gm_del_shipping_mail, []}).
gm_del_shipping_mail(Role = #role{m_mail = Mails}) ->
    NewMail = [Mail||Mail = #mail{subject = Sub} <- Mails, Sub =/= <<"远航夺宝活动排行奖励"/utf8>>],
    {ok, Role#role{m_mail = NewMail}}.

check_send_mail() ->
    Ms = ets:fun2ms(fun(Mail = #mail{subject = Subject}) when Subject =:= <<"星空试炼奖励"/utf8>> -> Mail end),
    case dets:select(mailbox, Ms, 1) of
        {[_|_], _} -> ok;
        _ -> {false, erlang:binary_to_atom(sys_lib:srv_id(), utf8)}
    end.

check_del_mail(Role = #role{id = Id, m_mail = Mails}) ->
    DelList = del_list(),
    case lists:member(Id, DelList) of
        true ->
            NewMail = lists:keydelete(<<"组队竞技场排行奖励"/utf8>>, #mail.subject, Mails),
            {ok, Role#role{m_mail = NewMail}};
        _ ->
            {ok, Role}
    end.
%%    NewMail = lists:keydelete(<<"组队竞技场排行奖励"/utf8>>, #mail.subject, Mails),
%%%%    NewMail = [Mail||Mail = #mail{subject = Sub} <- Mails, Sub =/= <<"组队竞技场排行奖励"/utf8>>],
%%    {ok, Role#role{m_mail = NewMail}}.

%% @doc 删除指定
del_mail_by_subject() ->
    Ms = ets:fun2ms(fun(Mail = #mail{subject = Subject}) when Subject =:= <<"组队竞技场排行奖励"/utf8>> -> Mail end),
    L = dets:select(mailbox, Ms),
    DelList = del_list(),
    Fun = fun(Mail = #mail{sess = Sess, to = ToId}, Acc) ->
        case lists:member(ToId, DelList) of
            true ->
                case lists:keyfind(ToId, 1, Acc) of
                    false ->
                        dets:delete_object(mailbox, Mail),
                        [{ToId, Sess} | Acc];
                    _ ->
                        Acc
                end;
            _ ->
                Acc
        end
%%        case lists:member(ToId, DelList) of
%%            true ->
%%                dets:delete_object(mailbox, Mail),
%%                [{ToId, Sess} | Acc];
%%            _ ->
%%                Acc
%%        end
    end,
    Dels = lists:foldl(Fun, [], L),
    ?INFO("删除错误邮件~w", [Dels]),
    Dels.

gm_del_global_mail() ->
    gm_del_global_mail(?T("银魂原创图文攻略征集活动")).
gm_del_global_mail(Subject) ->
    ets:match_delete(mailbox_global, #gmail{subject = Subject, _='_'}),
    dets:match_delete(mailbox_global, #gmail{subject = Subject, _='_'}),
    role_group:apply(world, {?MODULE, gm_del_mail, [Subject]}).
gm_del_mail(Role = #role{m_mail = Mails}, Subject) ->
    NewMail = [Mail||Mail = #mail{subject = Sub} <- Mails, Sub =/= Subject],
    {ok, Role#role{m_mail = NewMail}}.

del_list() -> [].

%% 清除宝石bug邮件
ref_gemstone_mail() ->
    Dels = dets:match_object(mailbox, #mail{subject = ?T("装备宝石碎片返还"), _ = '_'}),
    del_mailbox(Dels).

%% ----------------------------------------------------
%% 外部接口
%% ----------------------------------------------------

%% @doc 邮件转换成客户端格式
to_cli(Mail) ->
    [do_to_cli(I) || I <- Mail].
do_to_cli(Mail = #mail{assets = [], items = []}) ->
    {Mail, 0};
do_to_cli(Mail) ->
    {Mail, 1}.

%% @doc 清空邮件
-spec clear(#role{}) -> {ok, #role{}}.
clear(Role) ->
    {ok, Role#role{m_mail = []}}.

%% @doc 增加邮件(角色进程内给自己发邮件请统一用这个，可以回滚，不要用send方法)
-spec add(Role :: #role{}, Info :: tuple()) -> {ok, NewRole :: #role{}} | {false, Why :: string()}.
add(Role = #role{id = Id, misc = Misc = #role_misc{mail_posting = Posting}}, Mail) ->
    NewPosting = [to_mail(Id, Mail) | Posting],
    Role1 = Role#role{misc = Misc#role_misc{mail_posting = NewPosting}},
    case Posting of
        [] ->
            Timer = #timer{id = mail_posting, timeout = 2000, times = 1, m = ?MODULE, f = post, a = []},
            {ok, role_timer:set(Timer, Role1)};
        _ ->
            {ok, Role1}
    end.

%% 缓存到达通知
post(#role{misc = #role_misc{mail_posting = []}}) ->
    ok;
post(Role = #role{misc = Misc = #role_misc{mail_posting = L}, m_mail = Mailbox}) ->
    Now = date:unixtime(),
    NewL = split_mail([M#mail{rev_ts = Now}|| #mail{time_out = TimeOut} = M <- L, (TimeOut =:= 0 orelse TimeOut > Now)], []),
    [log:save(log_mail, {NM}) || NM <- NewL],
    {Mbox, NewL1} = merge_mail(NewL, Mailbox, []),
    sys_conn:pack_send(10803, {to_cli(NewL1)}),
    %% 屏幕下方提示
    notice_below:send(mail),
    {ok, set_timer(Role#role{m_mail = Mbox, misc = Misc#role_misc{mail_posting = []}}, Now)}.

%% @doc 启动
-spec start_link() -> {ok, pid()} | ignore | {error, term()}.
start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

%% @doc 邮件发送接口(支持跨服发送)
-spec send(#mail{}) -> ok | {error, term()}.
send([]) -> ok;
send([Mail | T]) ->
    send(Mail),
    send(T);
send(Mail = #mail{to = {_, SrvId}}) ->
    cluster_lib:call(SrvId, mail, local_send, [Mail]).

%% @doc 邮件发送接口(支持跨服发送)
-spec send(#role{} | role_id(), tuple()) -> ok | {error, term()}.
send([], _Mail) -> ok;
send([RoleInfo | T], Mail) ->
    send(RoleInfo, Mail),
    send(T, Mail);
send(#role{id = Id}, Mail) ->
    send(Id, Mail);
send({_, <<>>}, _Mail) ->
    ok;
send(RoleId = {_, SrvId}, Mail) ->
    cluster_lib:call(SrvId, mail, local_send, [RoleId, Mail]).

%% @doc 本服邮件发送接口
-spec local_send(#mail{} | [#mail{}]) -> ok | {error, term()}.
local_send(Mail) ->
    ?MODULE ! {send, Mail},
    ok.

%% @doc 客服反馈接口
-spec feedback(#feedback{}) -> ok.
feedback(FeedBack) ->
    ?MODULE ! {add_feedback, FeedBack},
    ok.

%% @doc 邮件发送接口
-spec local_send(#role{} | role_id(), tuple()) -> ok | {error, term()}.
local_send([], _Mail) -> ok;
local_send([RoleInfo | T], Mail) ->
    local_send(RoleInfo, Mail),
    local_send(T, Mail);
local_send(#role{id = Id}, Mail) ->
    local_send(Id, Mail);
local_send(To, Mail) ->
    NewMail = to_mail(To, Mail),
    local_send(NewMail).

%% 转换成邮件
-spec to_mail(tuple(), tuple()) -> #mail{}.
to_mail(_To, Mail = #mail{}) ->
    Mail;
to_mail(To, {Title, Content}) ->
    to_mail(To, {Title, Content, [], [], ?mail_remark_default});
to_mail(To, {Title, Content, Assets, Items}) ->
    to_mail(To, {Title, Content, Assets, Items, ?mail_remark_default});
to_mail(To, {Title, Content, Assets, Items, Source}) ->
    to_mail(To, {Title, Content, Assets, Items, Source, 0});
to_mail(To, {Title, Content, Assets, Items, Source, TimeOut}) ->
    to_mail(To, {Title, Content, Assets, Items, Source, TimeOut, date:unixtime()});
to_mail(To, {Title, Content, items, Items, Source, TimeOut, SendTime}) ->
    {Assets0, Items0} = format:split_assets_items(Items),
    to_mail(To, {Title, Content, Assets0, Items0, Source, TimeOut, SendTime});
to_mail(To, {Title, Content, Assets, Items, Source, TimeOut, SendTime}) ->
    to_mail(To, #{title=>Title, content=>Content, assets=>Assets, items=>Items, source=>Source, timeout=>TimeOut, send_time=>SendTime});
to_mail(To, {Title, Content, Assets, Items, Source = ?mail_remark_feedback, TimeOut, SendTime, UniqueId}) ->  %% 特殊处理的，可评价的邮件，UniqueId为后台传过来
    to_mail(To, #{title=>Title, content=>Content, assets=>Assets, items=>Items, source=>Source, timeout=>TimeOut, send_time=>SendTime, type=>?mail_feedback, feedback_id => UniqueId});
to_mail(To = {_, SrvId}, Map = #{type := ?mail_feedback, feedback_id := UniqueId}) ->
    {Assets0, Items0} = format:split_assets_items(maps:get(items, Map, [])),
    Sess = {?mail_sess_id, SrvId},
    Now = date:unixtime(),
    SendTime = maps:get(send_time, Map, Now),
    TimeOut = maps:get(timeout, Map, Now + ?day_s(7)),
    NewFeedBack = #feedback{sess = Sess, rid = To, feedback_id = UniqueId, status = ?feedback_undo, send_time = SendTime, time_out = TimeOut},
    feedback(NewFeedBack),
    #mail{
        sess = Sess
        ,type = ?mail_feedback
        ,to = To
        ,from = {0, SrvId}
        ,from_name = <<>>
        ,subject = maps:get(title, Map)
        ,content = maps:get(content, Map)
        ,source = maps:get(source, Map, ?mail_remark_default)
        ,assets = format:to_assets(item_lib:merge(Assets0, maps:get(assets, Map, [])))
        ,items = format:to_items(Items0, mail)
        ,send_time = SendTime
        ,time_out = TimeOut
        ,can_del = maps:get(can_del, Map, 1)
    };
to_mail(To = {_, SrvId}, Map) ->
    {Assets0, Items0} = format:split_assets_items(maps:get(items, Map, [])),
    #mail{
        sess = {?mail_sess_id, SrvId}
        ,type = maps:get(type, Map, ?mail_system)
        ,to = To
        ,from = {0, SrvId}
        ,from_name = <<>>
        ,subject = maps:get(title, Map)
        ,content = maps:get(content, Map)
        ,source = maps:get(source, Map, ?mail_remark_default)
        ,assets = format:to_assets(item_lib:merge(Assets0, maps:get(assets, Map, [])))
        ,items = format:to_items(Items0, mail)
        ,send_time = maps:get(send_time, Map, date:unixtime())
        ,time_out = maps:get(timeout, Map, 0)
        ,can_del = maps:get(can_del, Map, 1)
    }.

%% @doc 群发邮件 必须保证所有接收者为本服成员
-spec group_send([role_id()], tuple()) -> ok.
group_send(RoleIds = [To | _], Mail) ->
    Mail1 = to_mail(To, Mail),
    ?MODULE ! {group_send, RoleIds, Mail1};
group_send(_, _Mail) -> ok.

%% @doc 发送全服邮件
-spec global_send(#gmail{}) -> ok.
global_send(GMail = #gmail{end_time = 0, start_time = StartTime}) ->
    global_send(GMail#gmail{end_time = max(date:unixtime(), StartTime) + 864000});
global_send(GMail = #gmail{}) ->
    ?MODULE ! {global_send, GMail}.

%% @doc 登录时收取邮件
-spec login(#role{}) -> ok | {ok, #role{}}.
login(#role{pid = Pid}) ->
    role:apply(async, Pid, {fun mail_arrive/2, [login]}),
    role:apply(async, Pid, {fun apply_gmail/3, [all, login]}),
    ok.

%% 角色退出处理
logout(Role) ->
    post(Role).

%% @doc 检查全服邮件
-spec check_gmail(Id::pos_integer()) -> ok.
check_gmail(all) ->
    role_group:apply(world, {fun apply_gmail/3, [all, login]});
check_gmail(Id) ->
    ?MODULE ! {check_gmail, Id}.

%% ----------------------------------------------------
%% 内部处理
%% ----------------------------------------------------

init([]) ->
    ?INFO("[~w] 正在启动...", [?MODULE]),
    process_flag(trap_exit, true),
    %% 初始化邮件会话ID计数器
    case sys_env:get(mail_sess_id) of
        SessId when is_integer(SessId) -> ignore;
        _ -> sys_env:set(mail_sess_id, 1)
    end,
    %% 未收取邮箱
    dets:open_file(mailbox, [{file, "./dets/mailbox.dets"}, {keypos, #mail.to}, {type, duplicate_bag}]),
    dets:open_file(mailbox_global, [{file, "./dets/mailbox_global.dets"}, {keypos, #gmail.id}, {type, set}]),
    ets:new(mailbox_global, [set, named_table, public, {keypos, #gmail.id}]),
    dets:open_file(mailbox_feedback, [{file, "./dets/mailbox_feedback.dets"}, {keypos, #feedback.sess}, {type, set}]),
    ets:new(mailbox_feedback, [set, named_table, public, {keypos, #feedback.sess}]),
    do_init(),
    self() ! loop,
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(global_send_mail, State) ->
%%    Now = date:unixtime(),
%%    GMail = #gmail{id = {fuli_mail,Now}, subject = ?T("福利"), content = ?T("每日福利"), assets = [{3, 2000}],  start_time = Now, end_time = Now+?day_s, conds = [], source = ?mail_remark_default},
%%
%%    self() ! {global_send, GMail},
%%
%%    EndTime = date:next_diff([{5,0,0}, {12,0,0}, {18,0,0}]),
    catch erlang:cancel_timer(get(fuli_global_send_mail)),
%%    put(fuli_global_send_mail, erlang:send_after(EndTime * 1000, self(), global_send_mail)),
    {noreply, State};

%% 发放全服邮件
handle_info({global_send, GMail = #gmail{id = Id}}, State) ->
    ets:insert(mailbox_global, GMail),
    dets:insert(mailbox_global, GMail),
    self() ! {check_gmail, Id},
    {noreply, State};

%% 检查全服邮件
handle_info({check_gmail, Id}, State) ->
    Now = date:unixtime(),
    case ets:lookup(mailbox_global, Id) of
        [#gmail{start_time = StartTime}] when StartTime > Now -> %% 时间没到
            util:set_timer({check_gmail,Id}, min(864000, StartTime - Now), {check_gmail, Id});
        [Gmail = #gmail{end_time = EndTime, type = ?gmail_type_online}] when Now < EndTime -> %% 进行中(只处理一次 要求处理时在线)
            role_group:apply(world, {fun apply_gmail/3, [Gmail, {Now, new_mail}]}),
            ets:delete(mailbox_global, Id),
            dets:delete(mailbox_global, Id);
        [Gmail = #gmail{end_time = EndTime}] when Now < EndTime -> %% 进行中
            role_group:apply(world, {fun apply_gmail/3, [Gmail, {Now, new_mail}]}),
            util:set_timer({check_gmail,Id}, min(864000, EndTime - Now), {check_gmail, Id});
        [_] ->
            ets:delete(mailbox_global, Id),
            dets:delete(mailbox_global, Id);
        _ -> skip
    end,
    {noreply, State};

%% 群发邮件
handle_info({group_send, Rids, Mail}, State) ->
    do_group_send(20, Rids, Mail),
    {noreply, State};

%% 投递邮件(异步)
handle_info({send, [M1,M2,M3,M4,M5,M6,M7,M8,M9,M10 | T]}, State) ->
    do_send([M1,M2,M3,M4,M5,M6,M7,M8,M9,M10]),
    erlang:send_after(100, self(), {send, T}),
    {noreply, State};
handle_info({send, Mail}, State) ->
    do_send(Mail),
    {noreply, State};

%% 存储客服反馈（异步）
handle_info({add_feedback, FeedBack}, State) ->
    ets:insert(mailbox_feedback, FeedBack),
    dets:insert(mailbox_feedback, FeedBack),
    {noreply, State};

%% 内循环
handle_info(loop, State) ->
    sys_env:save_counter(mail_sess_id, 0), %% 定时保存sess_id计数器
    erlang:send_after(10000, self(), loop),
    {noreply, State};

handle_info(Info, State) ->
    ?ERR("收到未知消息: ~w", [Info]),
    {noreply, State}.

terminate(_Reason, _State) ->
    ?INFO("[~w] 正在关闭...", [?MODULE]),
    dets:insert(mailbox_feedback, ets:tab2list(mailbox_feedback)),
    sys_env:save_counter(mail_sess_id, 0), %% 定时保存sess_id计数器
    util:close_dets(mailbox),
    ?INFO("[~w] 关闭完成", [?MODULE]),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% ----------------------------------------------------
%% 私有函数
%% ----------------------------------------------------

%% 群发邮件
do_group_send(_, [], _Mail) ->
    ok;
do_group_send(0, Rids, Mail) ->
    erlang:send_after(20, self(), {group_send, Rids, Mail});
do_group_send(N, [To = {_, SrvId} | T], Mail) ->
    NewMail = Mail#mail{sess = {?mail_sess_id, SrvId}, to = To},
    do_send(NewMail),
    do_group_send(N - 1, T, Mail).

%% 邮件发送处理
do_send([I | T]) ->
    do_send(I),
    do_send(T);
do_send(Mail = #mail{time_out = 0}) ->
    do_send(Mail#mail{time_out = date:unixtime() + ?mail_timeout});
do_send(Mail = #mail{send_time = 0}) ->
    do_send(Mail#mail{send_time = date:unixtime()});
do_send(Mail = #mail{to = {Rid, SrvId}}) ->
    dets:insert(mailbox, Mail),
    case log_send(Mail) of 
        true -> catch log:save(log_mail, {Mail});
        _-> pass 
    end,
    case role_query:pid(by_id, Rid, SrvId) of
        {ok, Pid} -> role:apply(async, Pid, {fun mail_arrive/2, [new_mail]});
        _ -> ignore
    end;
do_send(_) ->
    ok.

log_send(#mail{source = ?mail_remark_log}) -> false; %% 接收到再写日志 减少后台压力
log_send(_) -> true.

%% 全服邮件处理
-spec apply_gmail(#role{}, all | list() | #gmail{}, tuple()) -> {ok, #role{}}.
apply_gmail(Role, all, Flag) ->
    Now = date:unixtime(),
    L = ets:tab2list(mailbox_global),
    L1 = [M || M <- L, M#gmail.start_time =< Now, M#gmail.end_time > Now + 20],
    apply_gmail(Role, L1, {Now, Flag});
apply_gmail(Role, [], _) ->
    {ok, Role};
apply_gmail(Role, [I | T], Opt) ->
    {ok, NRole} = apply_gmail(Role, I, Opt),
    apply_gmail(NRole, T, Opt);
apply_gmail(Role = #role{id = RoleId, m_mail = MailBox}, #gmail{id = Id, subject = Subject, content = Content, assets = Assets, items = Items, end_time = EndTime, source = Remark, conds = Conds, mail_type = MailType, can_del = CanDel}, {Now, Flag}) ->
    case var:get_var(Role, timeout, {?var_gmail, Id}) of
        0 ->
            case check_gmail_conds(Conds, Role) of
                true ->
                    Mail0 = to_mail(RoleId, #{title=>Subject, content=>Content, assets =>Assets, items=>Items, source=>Remark, timeout=>EndTime, type => MailType, can_del => CanDel}),
                    Mail = Mail0#mail{rev_ts = Now},
                    catch log:save(log_mail, {Mail}),
                    Mbox = [Mail | MailBox],
                    case Flag of
                        login -> skip;
                        _ -> sys_conn:pack_send(10803, {to_cli([Mail])})
                    end,
                    Role1 = var:set_var(Role, {timeout, EndTime + 86400}, {?var_gmail, Id}, Now),
                    {ok, set_timer(Role1#role{m_mail = Mbox}, Now)};
                _ ->
                    {ok, Role}
            end;
        _ ->
            {ok, Role}
    end.
check_gmail_conds([], _Role) ->
    true;
%% check_gmail_conds([{<<"career">>, NeedCareer} | _], #role{career = Career}) when NeedCareer =/= 0 andalso NeedCareer =/= Career ->
%%     false;
%% check_gmail_conds([{<<"sex">>, 1} | _], #role{sex = ?sex_male}) ->
%%     false;
%% check_gmail_conds([{<<"sex">>, 2} | _], #role{sex = ?sex_female}) ->
%%     false;
check_gmail_conds([{minlev, MinLev} | _], #role{lev = Lev}) when Lev < MinLev ->
    false;
check_gmail_conds([{maxlev, MaxLev} | _], #role{lev = Lev}) when Lev > MaxLev andalso MaxLev > 0 ->
    false;
check_gmail_conds([{minvip, MinVipLev} | _], #role{m_vip = #m_vip{lev = VipLev}}) when VipLev < MinVipLev ->
    false;
check_gmail_conds([{maxvip, MaxVipLev} | _], #role{m_vip = #m_vip{lev = VipLev}}) when VipLev > MaxVipLev andalso MaxVipLev > 0 ->
    false;
check_gmail_conds([{reg_time_start, RegStartTime} | _], #role{reg_time = RegTime}) when RegTime < RegStartTime ->
    false;
check_gmail_conds([{reg_time_end, RegEndTime} | _], #role{reg_time = RegTime}) when RegTime > RegEndTime andalso RegEndTime > 0 ->
    false;
check_gmail_conds([{login_time_start, LoginStartTime} | _], #role{login = #login{login_time = LoginTime}}) when LoginTime < LoginStartTime ->
    false;
check_gmail_conds([{login_time_end, LoginEndTime} | _], #role{login = #login{login_time = LoginTime}}) when LoginTime > LoginEndTime andalso LoginEndTime > 0 ->
    false;
check_gmail_conds([{logout_time_start, LogoutStartTime} | _], #role{login = #login{prev_logout_time = LogoutTime}}) when LogoutTime < LogoutStartTime ->
    false;
check_gmail_conds([{logout_time_end, LogoutEndTime} | _], #role{login = #login{prev_logout_time = LogoutTime}}) when LogoutTime > LogoutEndTime andalso LogoutEndTime > 0 ->
    false;
check_gmail_conds([{channel_names, ChannelNames} | T], Role = #role{channel = Channel}) when is_list(ChannelNames) ->
    case ChannelNames =:= [] orelse lists:member(Channel, ChannelNames) of
        true -> check_gmail_conds(T, Role);
        _ -> false
    end;
check_gmail_conds([{platform_names_not, PlatformNames} | T], Role = #role{platform = Platform}) when is_list(PlatformNames) ->  %% 要屏蔽的平台
    case PlatformNames =:= [] orelse not lists:member(Platform, PlatformNames) of
        true -> check_gmail_conds(T, Role);
        _ -> false
    end;
check_gmail_conds([{is_adventure, 0} | T], Role = #role{m_adventure = #m_adventure{plist = PList}}) -> %% 是否正在参加冒险
    case PList of
        [] -> check_gmail_conds(T, Role);
        _ -> false
    end;
check_gmail_conds([{role_weekly_report, _} | T], Role = #role{id = RoleId}) -> %% 是否有周报数据
    case role_weekly_mgr:has_last_week_data(RoleId) of
        true -> check_gmail_conds(T, Role);
        _ -> false 
    end;
check_gmail_conds([Cond = #condition{} | T], Role) ->
    case role_cond:check(Cond, Role) of
        true -> check_gmail_conds(T, Role);
        _ -> false
    end;
check_gmail_conds([_ | T], Role) ->
    check_gmail_conds(T, Role).

%% 新邮件到达通知
mail_arrive(Role = #role{id = RoleId, m_mail = Mailbox}, Flag) ->
    Now = date:unixtime(),
    case recv(RoleId) of
        %% 如果收取失败则不管了，重新上线会收取到的
        {error, _} ->
            {ok, set_timer(Role, Now)};
        ok when Flag =:= login ->
            Mbox = clean(Mailbox, Now, Flag, []),
            {ok, set_timer(Role#role{m_mail = Mbox}, Now)};
        ok -> ok;
        {ok, L} when Flag =:= login ->
            NewL = split_mail([M#mail{rev_ts = Now}|| #mail{time_out = TimeOut} = M <- L, (TimeOut =:= 0 orelse TimeOut > Now)], []),
            [log:save(log_mail, {NM}) || NM <- NewL, not log_send(NM)],
            {NewMailbox, _} = merge_mail(NewL, Mailbox, []),
            %% 达到邮件上限后执行邮件清理程序
            %% @todo 此处还有必要优化一下
            %%Len = length(NewMailbox),
            Mbox = clean(NewMailbox, Now, Flag, []),
            {ok, set_timer(Role#role{m_mail = Mbox}, Now)};
        {ok, L} ->
            NewL = split_mail([M#mail{rev_ts = Now}|| #mail{time_out = TimeOut} = M <- L, (TimeOut =:= 0 orelse TimeOut > Now)], []),
            [log:save(log_mail, {NM}) || NM <- NewL, not log_send(NM)],
            case NewL of
                [_ | _] ->
                    sys_conn:pack_send(10803, {to_cli(NewL)}),
                    %% 屏幕下方提示
                    notice_below:send(mail);
                _ -> skip
            end,
            {NewMailbox, _} = merge_mail(NewL, Mailbox, []),
            {ok, set_timer(Role#role{m_mail = NewMailbox}, Now)}
    end.

merge_mail([], L, NewL) ->
    {L, NewL};
%%merge_mail([M = #mail{subject = <<"组队竞技场排行奖励"/utf8>>} | T], L, NewL) ->
%%    case lists:keymember(<<"组队竞技场排行奖励"/utf8>>, #mail.subject, L) of
%%        true ->
%%            ?ERR("存在重复邮件:~w", [M]),
%%            merge_mail(T, L, NewL);
%%        false -> merge_mail(T, [M | L], [M | NewL])
%%    end;
merge_mail([M = #mail{sess = Sess} | T], L, NewL) ->
    case lists:keymember(Sess, #mail.sess, L) of
        true -> 
            ?ERR("存在重复邮件:~w", [Sess]),
            merge_mail(T, L, NewL);
        false -> merge_mail(T, [M | L], [M | NewL]) 
    end.


%% 邮件拆分
split_mail([], List) -> 
    List;
split_mail([Mail = #mail{sess = {_, SrvId}, items = Items} | T], List) when length(Items) > ?mail_max_item_num ->
    {T1, T2} = list_util:split(?mail_max_item_num, Items),
    split_mail([Mail#mail{sess = {?mail_sess_id, SrvId}, items = T2, assets = []} | T], [Mail#mail{items = T1} | List]);
split_mail([Mail | T], List) ->
    split_mail(T, [Mail | List]).

%% @doc 检查过期邮件
-spec check_timeout(#role{}) -> ok | {ok, #role{}}.
check_timeout(Role = #role{m_mail = ML}) ->
    Now = date:unixtime(),
    NRole = Role#role{m_mail = clean(ML, Now, timeout, [])},
    {ok, set_timer(NRole, Now)}.

%% 设置邮件定时器
set_timer(Role = #role{m_mail = ML}, Now) ->
    case min_timeout(ML, Now, 0) of
        0 -> skip;
        Time -> role:set_ms_timer(mail_timeout_timer, Time * 1000, {?MODULE, check_timeout, []})
    end,
    Role.
min_timeout([], _Now, T) -> T;
min_timeout([#mail{time_out = 0} | T], Now, Time) ->
    min_timeout(T, Now, Time);
min_timeout([#mail{time_out = To} | T], Now, Time) when Time =/= 0 ->
    min_timeout(T, Now, min(max(To - Now, 1), Time));
min_timeout([#mail{time_out = To} | T], Now, _Time) ->
    min_timeout(T, Now, max(To - Now, 1)).

%% @doc 收取邮件
-spec recv(role_id()) -> ok | {ok, [#mail{}]} | {error, term()}.
recv(RoleId) ->
    case catch dets:lookup(mailbox, RoleId) of
        MailList = [#mail{} | _] ->
            del_mailbox(MailList),
            NewMailList = [Mail#mail{items = [item_ver:do(I, #{}) || I <- Items]} || Mail = #mail{items = Items} <- MailList],
            {ok, NewMailList};
        [] ->
            ok;
        Err ->
            ?ERR("收取邮件时发生异常: ~w", [Err]),
            {error, ?T("邮件系统暂时不可用，请稍后再试")}
    end.
del_mailbox([]) -> ok;
del_mailbox([_Mail = #mail{sess = Sess, to = To, send_time = SendTime} | T]) ->
    ?DEBUG("邮件接收，删除投递邮件:~w", [Sess]),
    dets:match_delete(mailbox, #mail{sess = Sess, to = To, send_time = SendTime, _='_'}),
    %% dets:delete_object(mailbox, Mail),
    del_mailbox(T).

%% 清理过期邮件
clean([], _Now, _Flag, L) ->
    SortL = lists:reverse(lists:keysort(#mail.send_time, L)),
    lists:sublist(SortL, ?mail_max_num);
clean([M = #mail{time_out = To} | T], Now, Flag, L) when Now >= To andalso To > 0 ->
    push_del(M, Flag),
    clean(T, Now, Flag, L);
clean([M = #mail{rev_ts = 0} | T], Now, Flag, L) ->
    clean(T, Now, Flag, [M#mail{rev_ts = Now} | L]);
clean([M = #mail{sess = Sess, rev_ts = Ts} | T], Now, Flag, L) when Now - Ts < ?mail_timeout * 2  ->
    case lists:keymember(Sess, #mail.sess, L) of 
        true -> 
            ?ERR("存在重复邮件:~w", [Sess]),
            clean(T, Now, Flag, L);
        _ -> clean(T, Now, Flag, [M | L]) 
    end;
clean([M | T], Now, Flag, L) ->
    push_del(M, Flag),
    clean(T, Now, Flag, L).
push_del(#mail{sess = Sess}, timeout) ->
    sys_conn:pack_send(10804, {[Sess], <<>>});
push_del(_M, _Flag) ->
    ok.

%% 初始化处理
do_init() ->
    Num = dets:info(mailbox, size),
    Now = date:unixtime(),
    TimeOutT = if
        Num > 10000 -> Now - ?day_s(30); %% 一万封信件以上一个月
        true -> Now - ?day_s(90) %% 三个月
    end,
    put(del_mailbox, []),
    Fun = fun(Mail = #mail{send_time = Ts}) when Ts < TimeOutT ->
            put(del_mailbox, [Mail | get(del_mailbox)]),
            continue;
        (Mail = #mail{time_out = To}) when Now >= To andalso To > 0 ->
            put(del_mailbox, [Mail | get(del_mailbox)]),
            continue;
        (_Mail = #mail{items = _Items}) ->
            %% NewMail = Mail#mail{items = [item_ver:do(I, #{}) || I <- Items]},
            %% ets:insert(mailbox, NewMail),
            continue
    end,
    dets:traverse(mailbox, Fun),
    L = erase(del_mailbox),
    [dets:delete_object(mailbox, Mail) || Mail <- L],
    ?INFO("信件清除：~w -> ~w", [Num, dets:info(mailbox, size)]),
    Fun1 = fun(GMail = #gmail{id = Id}) ->
         ets:insert(mailbox_global, GMail),
         self() ! {check_gmail, Id},
         continue
    end,
    dets:traverse(mailbox_global, Fun1),
    dets:to_ets(mailbox_feedback, mailbox_feedback),
    ok.

%% ----------------------------------------------------
%% 测试
%% ----------------------------------------------------

%% (zone@game.dev)20> mail:t(100000).
%% "send" [total: 2940(3157)ms avg: 29.400(31.570)us]
%% "recv" [total: 4400(4675)ms avg: 44.000(46.750)us]
%% ========================================================================
%% send                 =   2940.00ms [  100.00%]   3157.00ms [  100.00%]
%%                 recv =   4400.00ms [  149.66%]   4675.00ms [  148.08%]
%% ========================================================================

t(N) ->
    M = #mail{
        sess = {?mail_sess_id, sys_lib:srv_id()}
        ,from = {0, sys_lib:srv_id()}
        ,send_time = date:unixtime()
        ,type = ?mail_system
        ,subject = ?T("邮件标题邮件标题邮件标题邮件标题邮件标题邮件标题邮件标题邮件标题邮件标题")
        ,content = ?T("邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容邮件内容")
    },
    F1 = fun(I) ->
            Rid = I rem 1000 + 1,
            send(M#mail{to = {Rid, sys_lib:srv_id()}})
    end,
    F2 = fun(I) ->
            Rid = I rem 1000 + 1,
            recv({Rid, sys_lib:srv_id()})
    end,
    ptester:run(N,
        [
            {"send", F1}
            ,{"recv", F2}
        ]
    ).
