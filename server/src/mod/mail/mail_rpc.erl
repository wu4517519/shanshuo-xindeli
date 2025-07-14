%%%-------------------------------------------------------------------
%%% @author whjing2012@163.com
%%%-------------------------------------------------------------------
-module(mail_rpc).
-author("Zhao").

%% API
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("mail.hrl").
-include("assets.hrl").
-include("gain.hrl").
-include("log.hrl").
-include("holiday.hrl").

%% 分页读取邮件列表
handle(10800, {}, #role{m_mail = MailL}) ->
    case [1 || #mail{read_time = 0} <- MailL] of 
        [_ | _] -> notice_below:send(mail);
        _ -> skip 
    end,
    {reply, {mail:to_cli(MailL)}};

%% 提取单个邮件的附件
handle(10801, {Id,SrvId}, Role = #role{m_mail = MailL}) ->
    case recv_rewards(Role, lists:keyfind({Id,SrvId}, #mail.sess, MailL)) of
        {ok, NRole, GL, _NewMail} ->
            notice:assets(GL),
            {sync, {Id, SrvId, ?true, ?T("收取附件成功")}, NRole};
        {false, Why} ->
            {reply, {Id, SrvId, ?false, Why}}
    end;

%% 一键提取附件
handle(10802, _Data, Role = #role{m_mail = MailL}) ->
    role:send_buff_begin(),
    log:buff_start(),
    {Msg, NRole, L, GL} = recv_all_rewards(MailL, Role, [], [], [], <<>>),
    notice:assets(GL),
    log:buff_commit(),
    role:send_buff_flush(),
    {sync, {L, Msg},NRole};

handle(10804, {DelIds}, Role = #role{m_mail = MailL}) ->
    {NewL, NewDelIds} = del_mail(DelIds, MailL, []),
    NRole = Role#role{m_mail = NewL},
    {reply, {NewDelIds, ?T("删除成功")}, NRole};

%% 读取邮件
handle(10805, {Id,SrvId}, Role = #role{m_mail = MailL}) ->
    case lists:keyfind({Id,SrvId}, #mail.sess, MailL) of
        %% #mail{assets = [], items = [], subject = _Subject} -> %% 没有附件 直接删除掉
        %%     NRole = Role#role{m_mail = lists:keydelete({Id,SrvId},#mail.sess,MailL)},
        %%     sys_conn:pack_send(10804, {[{Id,SrvId}], <<>>}),
        %%     {reply, {Id, SrvId, ?true, ?T("读取邮件成功"), date:unixtime(), 1}, NRole};
        Mail = #mail{read_time = 0} ->
            Now = date:unixtime(),
            NRole = Role#role{m_mail = lists:keyreplace({Id,SrvId},#mail.sess,MailL, Mail#mail{read_time = Now, status = ?mail_read})},
            {reply, {Id, SrvId, ?true, ?T("读取邮件成功"), Now, 0}, NRole};
        #mail{} ->
            {reply, {Id, SrvId, ?true, ?T("读取邮件成功"), date:unixtime(), 0}};
        _ ->
            {reply, {Id, SrvId, ?true, ?T("邮件不存在"), 0, 1}}
    end;

%% 获取指定邮件内容
handle(10806, {Id, SrvId}, #role{m_mail = MailL}) ->
    case lists:keyfind({Id, SrvId}, #mail.sess, MailL) of 
        Mail = #mail{} ->
            {reply, {Mail}};
        _ ->
            ok 
    end;

%% GM反馈
handle(10810, {Type, Title, Content, Phone, Email, PhoneInfo, Id}, Role) ->
    case feedback:submit(Role, Type, Title, Content, Phone, Email, PhoneInfo, Id) of
        {false, Reason} ->
            {reply, {?false, Reason, Id}};
        {ok, NRole, FeedId} ->
            {reply, {?true, ?T("您的建议我们已经收到，感谢您对游戏的支持！"), FeedId}, NRole}
    end;

%% 评价GM反馈
handle(10811, {Id, 0}, #role{id = RoleId}) ->
    feedback_mgr:info({do_finish, RoleId, Id}),
    {reply, {?true, <<>>}};
handle(10811, {Id, Score}, Role) ->
    case feedback:reply_submit(Role, Id, Score) of
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole} when Score == 0 ->
            {reply, {?true, <<>>}, NRole};
        {ok, NRole} ->
            {reply, {?true, ?T("感谢您的评价！")}, NRole}
    end;

%%%% 获取反馈状态
%%handle(10812, {Id, SrvId}, #role{m_mail = MailL}) ->
%%    case lists:keyfind({Id,SrvId}, #mail.sess, MailL) of
%%        #mail{type = ?mail_feedback} ->
%%            case feedback:get_feedback({Id, SrvId}) of
%%                {ok, #feedback{status = Status, score = Score}} ->
%%                    {reply, {Id, SrvId, Status, Score}};
%%                _ ->
%%                    {reply, {Id, SrvId, ?feedback_ban, 0}}
%%            end;
%%        #mail{} ->
%%            ok;
%%        _ ->
%%            ok
%%    end;

%% 获取反馈记录
handle(10813, {}, Role) ->
    feedback:info(Role),
    ok;

%% 获取反馈详情
handle(10814, {Id}, #role{id = RoleId}) ->
    case feedback_mgr:get_log_info(RoleId, Id) of
        Info = #role_feedback_info{status2 = Status2} ->
            case Status2 == 0 of
                true ->
                    feedback_mgr:info({read_feedback, RoleId, Id});
                _ -> skip
            end,
            {reply, {Info}};
        _ ->
            {reply, {#role_feedback_info{}}}
    end;

handle(_Cmd, _Data, _Role) -> {error, unknown_cmd}.

%%------------------------------
%% 处理附件收取
recv_rewards(_Role, #mail{assets = [], items = []}) ->
    {false, ?T("邮件没有附件")};
recv_rewards(Role = #role{m_mail = MailL}, Mail = #mail{sess = Sess, assets = Assets, items = Items, source = Remark, subject = Title}) ->
    GL = [#gain{label = item_data:assets_code2atom(Code), val = Val} || {Code,Val} <- Assets],
    NewGL = [#gain{label = items, val = Items} | GL],
    role:send_buff_begin(),
    case role_gain:do(Role, NewGL) of
        {false, _Gain} ->
            role:send_buff_clean(),
            ?ERR("====main_gain_err=~w", [_Gain]),
            {false, ?T("你的背包空间不足，无法收取附件")};
        {ok, Role1} ->
            role:send_buff_flush(),
            %% NRole = Role1#role{m_mail = lists:keydelete(Sess, #mail.sess, MailL)},
            NewMail = Mail#mail{assets = [], items = [], status = ?mail_reward, read_time = date:unixtime()},
            NRole = Role1#role{m_mail = lists:keyreplace(Sess, #mail.sess, MailL, NewMail)},
            holiday:push_bid_can_reward(NRole, ?hd_93042_func_return_exchange),
            log:save(log_mail, {Role, Mail}),
            log:log_assets(Assets, Role, NRole, ?log_mail_gain, util:fbin("标题:~ts;~ts", [Title, Remark])),
            log:gain_item(Items, NRole, ?log_mail_gain),
            %% sys_conn:pack_send(10804, {[Sess], <<>>}),
            {ok, NRole, NewGL, NewMail}
    end;
recv_rewards(_Role, _) ->
    {false, ?T("邮件不存在")}.

%% 提取所有附件
recv_all_rewards([], Role, [], [], _, <<>>) ->
    {?T("没有附件可收取"), Role, [], []};
recv_all_rewards([], Role, [], [], _, Reason) ->
    {Reason, Role, [], []};
recv_all_rewards([], Role, L, GL, NewL, _Reason) ->
    {?T("收取附件成功"), Role#role{m_mail = NewL}, L, GL};
recv_all_rewards([M = #mail{assets = [], items = []} | T], Role, L, GL, NewL, Reason) ->
    recv_all_rewards(T, Role, L, GL, [M | NewL], Reason);
recv_all_rewards([Mail = #mail{sess = {Id,SrvId}} | T], Role, L, GL, NewL, Reason) ->
    case recv_rewards(Role, Mail) of
        {ok, NRole, AddGL, NewMail} ->
            recv_all_rewards(T, NRole, [{Id, SrvId, date:unixtime()} | L], AddGL ++ GL, [NewMail | NewL], Reason);
        {false, NewReason} ->
            recv_all_rewards(T, Role, L, GL, [Mail | NewL], NewReason)
    end.

%% 删除邮件
del_mail([], MailL, DelIds) ->
    {MailL, DelIds};
del_mail([Id | T], MailL, DelIds) ->
    case lists:keyfind(Id, #mail.sess, MailL) of
        #mail{assets = [], items = []} ->
            del_mail(T, lists:keydelete(Id, #mail.sess, MailL), [Id | DelIds]);
        _ ->
            del_mail(T, MailL, DelIds)
    end.
