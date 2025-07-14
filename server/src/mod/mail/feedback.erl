%%----------------------------------------------------
% 反馈处理
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(feedback).
-export([
    submit/8
    ,reply_submit/3
    ,get_feedback/1
    ,info/1
    ,update_feed/2
]).
-include("common.hrl").
-include("role.hrl").
-include("link.hrl").
-include("assets.hrl").
-include("vip.hrl").
-include("mail.hrl").
-include("var.hrl").

%% @doc 获取反馈记录
info(Role) ->
    FeedLisst = feedback_mgr:get_log(Role),
    PushList = [Info#role_feedback_info{state = util:if_true(State == ?feedback_state_5, ?feedback_state_4, State)}|| Info = #role_feedback_info{state = State} <- FeedLisst],
    sys_conn:pack_send(10813, {PushList}),
    ok.

%% @doc 获取反馈记录
update_feed(Role = #role{id = RoleId}, Id) ->
    case feedback_mgr:get_log_info(RoleId, Id) of
        Info = #role_feedback_info{} ->
            sys_conn:pack_send(10814, {Info});
        _ ->
            skip
    end,
    {ok, Role}.

%% @doc 反馈提交处理
-spec submit(#role{}, integer(), bitstring(), bitstring(), bitstring(), bitstring(), bitstring(), pos_integer()) -> {false, bitstring()} | {ok, #role{}}.
submit(_Role, _Type, <<>>, _Content, _Phone, _Email, _PhoneInfo, _Id) ->
    {false, ?T("请填写标题")};
submit(_Role, _Type, _Title, <<>>, _Phone, _Email, _PhoneInfo, _Id) ->
    {false, ?T("请填写内容")};
submit(_Role, _Type, Title, _Content, _Phone, _Email, _PhoneInfo, _Id) when byte_size(Title) > 100 ->
    {false, ?T("标题长度过长")};
submit(_Role, _Type, _Title, Content, _Phone, _Email, _PhoneInfo, _Id) when byte_size(Content) > 1000 ->
    {false, ?T("内容长度过长")};
submit(Role = #role{account = Account, id = RoleId = {Rid, SrvId}, platform = Platform, zone_id = ZoneId, channel = ChannelName, name = Name, lev = Lev, link = #link{ip = IP}, package_name = PackageName, package_ver = PackageVer, app_name = AppName, os_ver = OsVer, m_vip = #m_vip{lev = VipLev}, assets = #assets{vip_exp = VipExp}}, Type, Title, Content1, Phone, Email, PhoneInfo, Id) ->
    case check_submit(Role, Type, Id) of
        true ->
            Url = lists:concat(["http://", game_lib:oss_url(),"/index.php/message/feedback"]),
            Time = date:unixtime(),
            Sign = string_util:md5(lists:concat([?b2l(?GAME_NAME), Time, ?OSS_KEY])),
            IPStr = log_util:ipstr(IP),
            FullName = <<>>,
            Image = <<>>,
            Content = util:fbin("~ts(id:~ts,ver:~ts,name:~ts,os:~ts)", [Content1, PackageName, PackageVer, AppName, OsVer]),
            FeedbackId = util:if_true(Type == 4, Id, var:get_var(Role, other, ?var_other_feedback_id, 1)),
            PushType = util:if_true(Type == 4, 1, Type),
            List = [{product_name, ?GAME_NAME}, {date_time, Time}, {sign, Sign}, {platform_name, Platform}, {channel_name, ChannelName}, {gameserver_no, ZoneId}, {role_id, Rid}, {role_name, Name}, {account, Account}, {lv, Lev}, {type, PushType}, {title, Title}, {content, Content}, {post_time, Time}, {ip, IPStr}, {phone, Phone}, {full_name, FullName}, {image, Image},{vip_lv, VipLev}, {amount, VipExp div 10},
                {order_id, util:fbin("~w_~s:~w", [Rid, SrvId, FeedbackId])}, {mail, Email}, {device, PhoneInfo}],
            Body = game_lib:to_url_body_str(List),
            case catch httpc:request(post, {Url, [], "application/x-www-form-urlencoded", Body}, [{timeout, 5000}], []) of
                {ok, {_StatusLine, _Headers, RtnBody}} ->
                    case ejson:decode(RtnBody) of
                        {[{<<"success">>, true} | _]} ->
                            NewRole =
                                case Type == 4 of
                                    true ->
                                        feedback_mgr:info({new_questions, RoleId, FeedbackId, Content1}),
                                        Role;
                                    _ ->
                                        RoleFeedInfo = #role_feedback_info{
                                            role_id = RoleId
                                            ,id = FeedbackId
                                            ,state = 1
                                            ,status2 = 1
                                            ,start_time = Time
                                            ,title = Title
                                            ,content = Content1
                                            ,questions_lists = [{Time, Content1}]
                                            ,answer_lists = [{Time, ?T("      亲爱的冒险者大人：您的问题已经成功提交，客服\n将在接到消息后1~2个工作日内给您反馈，请您耐心\n等待~")}]
                                        },
                                        feedback_mgr:info({new_feedback, RoleFeedInfo}),
                                        var:set_var(Role, other, ?var_other_feedback_id, FeedbackId + 1)
                                end,
                            {ok, NewRole, FeedbackId};
                        {[{<<"success">>, false},{<<"message">>, Msg}]} when is_binary(Msg) ->
                            {false, Msg};
                        _ ->
                            ?ERR("ret==>~ts", [RtnBody]),
                            {false, ?T("提交失败")}
                    end;
                {error, _Reason} ->
                    ?ERR("反馈接口提交异常~w", [_Reason]),
                    {false, ?T("提交失败")};
                Any ->
                    ?ERR("反馈接口提交异常~w", [Any]),
                    {false, ?T("提交失败")}
            end;
        {false, Msg} ->
            {false, Msg}
    end.

%% @doc 反馈评价
-spec reply_submit(#role{}, {integer(), bitstring()}, integer()) -> {false, bitstring()} | {ok, #role{}}.
reply_submit(_Role, _Id, Score) when Score < 1 orelse Score > 5->
    {false, ?T("请选择评分")};
reply_submit(Role = #role{id = RoleId = {Rid, Sid}}, Id, Score) ->
    case feedback_mgr:get_log_info(RoleId, Id) of
        #role_feedback_info{state = ?feedback_state_3} ->
            Url = lists:concat(["http://", game_lib:oss_url(),"/index.php/message/feedbackScore"]),
            Time = date:unixtime(),
            Sign = string_util:md5(lists:concat([?b2l(?GAME_NAME), Time, ?OSS_KEY])),
            Extend = lists:flatten(json:encode({struct,[{order_id, util:fbin("~w_~s:~w", [Rid, Sid, Id])}, {score, Score}]})),
            List = [{product_name, ?GAME_NAME}, {date_time, Time}, {sign, Sign}, {extend, Extend}],
            Body = game_lib:to_url_body_str(List),
            ?DEBUG("反馈请求本体 ~w", [Body]),
            case catch httpc:request(post, {Url, [], "application/x-www-form-urlencoded", Body}, [{timeout, 5000}], []) of
                {ok, {_StatusLine, _Headers, RtnBody}} ->
                    case ejson:decode(RtnBody) of
                        {[{<<"success">>, true} | _]} ->
                            feedback_mgr:info({do_score, RoleId, Id, Score}),
                            {ok, Role};
                        {[{<<"success">>, false},{<<"message">>, Msg}]} when is_binary(Msg) ->
                            {false, Msg};
                        _ ->
                            ?ERR("ret==>~ts", [RtnBody]),
                            {false, ?T("提交失败")}
                    end;
                {error, _Reason} ->
                    ?ERR("客服反馈评分接口提交异常~w", [_Reason]),
                    {false, ?T("提交失败")};
                Any ->
                    ?ERR("客服反馈评分接口提交异常~w", [Any]),
                    {false, ?T("提交失败")}
            end;
        #role_feedback_info{state = ?feedback_state_4} ->
            {false, ?T("已评分")};
        #role_feedback_info{} ->
            {false, ?T("该反馈不可评分")};
        _ ->
            {false, ?T("反馈不存在")}
    end.

%% 获取反馈状态
get_feedback(Sess) ->
    case ets:lookup(mailbox_feedback, Sess) of
        [F] -> {ok, F};
        _ -> false
    end.

%% 判断能否反馈
check_submit(#role{id = RoleId}, Type, Id) ->
%%    case role_misc:check_cd(feedback_cd_time, ?minu_ms(10)) of
    case role_misc:check_cd(feedback_cd_time, 1000) of
        false ->
            {false, ?T("提交过于频繁，请10分后再发送")};
        true when Type == 4 ->
            case feedback_mgr:get_log_info(RoleId, Id) of
                #role_feedback_info{state = ?feedback_state_2, questions_lists = QL} when length(QL) >= 10 ->
                    {false, ?T("追问问题已达上限，不能再追加了")};
                #role_feedback_info{state = ?feedback_state_2} ->
                    true;
                _ ->
                    {false, ?T("参数错误")}
            end;
        _ ->
            true
    end.