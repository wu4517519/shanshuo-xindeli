%%----------------------------------------------------
%  后台统一接口
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(adm).
-export([
    items/1

    ,send_mail/5
    ,global_mail/5
    ,silent/5
    ,unsilent/2
    ,lock/4
    ,unlock/2
    ,adm_set_title/2
    ,adm_rename/4
    ,pay/9
    ,adm_report_shield/4
    ,feedback_reply/6

    ,sync_scroll/1
    ,sync_board/1
    ,sync_ip_white_list/1
    ,sync_activity_config/1
    ,sync_questionnaire/1
    ,sync_vip_exclusive/1
    ,sync_shield_thesaurus/1
    ,sync_self_charge_account/1
    ,sync_ip_blockade/1
    ,sync_account_white_list/1
    ,sync_adult_config/1
    ,sync_device_black_list/1

    ,get_role/1
    ,get_role_list/1
    ,get_role_info/1
    ,get_role_weekly_info/3
    ,send_role_weekly_share_award/3
    ,send_role_carnival_share_award/3
    ,get_role_extend/3

    ,adm_guild_member/3
    ,adm_guild_clear/3
    ,adm_guild_blockade/3
    ,adm_guild_unblock/3
    ,adm_guild_dismiss/3
    ,adm_guild_transfer/5
    ,adm_guild_action/5
    ,adm_comment_action/5

    ,adm_restore/4
    ,adm_assets_as/6

    ,send_gift/1
    ,notice_bond/1
    ,adm_verify_face_icon/1
]).
-include("common.hrl").
-include("log.hrl").
-include("role.hrl").
-include("vip.hrl").
-include("assets.hrl").
-include("login.hrl").
-include("link.hrl").
-include("mail.hrl").
-include("role_query.hrl").
-include("charge.hrl").
-include("partner.hrl").
-include("guild.hrl").
-include("package.hrl").
-include("item.hrl").
-include("role_misc.hrl").
-include("role_online.hrl").
-include("notice.hrl").

%% @doc 物品格式化
-spec items(list()) -> list().
items(Items) ->
    do_items(Items, []).
do_items([], Items) ->
    Items;
do_items([[Bid,Bind,Num] | T], Items) ->
    do_items(T, [{Bid, Bind, Num} | Items]);
do_items([{Bid,Bind,Num} | T], Items) ->
    do_items(T, [{Bid, Bind, Num} | Items]).

cond_convert([], _L, Conds) ->
    Conds;
cond_convert([{Atom, Key} | T], L, Conds) ->
    case lists:keyfind(Key, 1, L) of 
        {Key, 0} when Key =/= sex -> cond_convert(T, L, Conds);
        {Key, Val}  -> cond_convert(T, L, [{Atom, Val} | Conds]);
        _ -> cond_convert(T, L, Conds)
    end.

%% @doc 2.1 邮件发放
-spec send_mail(Roles::list(), Title::bitstring(), Content::bitstring(), Items::list(), AdmName::bitstring()) -> {true, bitstring()} | {false, bitstring()}.
send_mail(Roles, Title, Content, Items, AdmName) ->
    case check_role_info(Roles, false, []) of
        {false, Reason} ->
            {false, Reason};
        {ok, RL} ->
            ?INFO("管理员[~ts]发送邮件 title:~ts roles:~w items:~w", [AdmName, Title, RL, Items]),
            {Assets, Items1} = format:split_assets_items(items(Items)),
            mail:send(RL, {Title, Content, Assets, Items1, ?mail_remark_php}),
            {true, ?LS("发送成功")}
    end.

%% @doc 2.2 全服邮件处理
-spec global_mail(Rules::any(), Title::bitstring(), Content::bitstring(), Items::list(), AdmName::bitstring()) -> {true, bitstring()} | {false, bitstring()}.
global_mail(Rules, Title, Content, Items, AdmName) ->
    try
        {L} =  ejson:decode(Rules),
        {_, Id} = lists:keyfind(<<"id">>, 1, L),
        ValidStartTime = list_util:keyfind(<<"valid_time_st">>, L, 0),
        ValidEndTime = list_util:keyfind(<<"valid_time_ed">>, L, 0),
        Now = date:unixtime(),
        case (ValidEndTime - max(Now, ValidStartTime)) > 864000 of
            _ when (Now >= ValidEndTime orelse ValidStartTime >= ValidEndTime) andalso ValidEndTime > 0 ->
                {false, ?LS("不能发送已过期邮件")};
            true ->
                {false, ?LS("全服邮件有效期不能超过10天")};
            _ ->
                {Assets, Items1} = format:split_assets_items(items(Items)),
                ChannelNames = format_channels(L),
                L1 = cond_convert([{minlev, <<"minlv">>},{maxlev,<<"maxlv">>},{minvip,<<"minviplv">>},{maxvip,<<"maxviplv">>},{reg_time_start,<<"reg_time_st">>},{reg_time_end,<<"reg_time_ed">>},{login_time_start,<<"login_time_st">>},{login_time_end,<<"login_time_end">>},{logout_time_start,<<"logout_time_start">>},{logout_time_end,<<"logout_time_ed">>},{sex, <<"sex">>}, {career,<<"career">>}], L, []),
                Conds = [{channel_names, ChannelNames} | L1],
                GMail = #gmail{id = {adm_mail,Id}, subject = Title, content = Content, assets = Assets, items = Items1, start_time = ValidStartTime, end_time = ValidEndTime, conds = Conds, source = ?mail_remark_php},
                mail:global_send(GMail),
                ?INFO("管理员[~ts]发送全服邮件:~ts ==> ~w", [AdmName, Title, Rules]),
                {true, ?LS("发送成功")}
        end
    catch
        T:X ->
            ?ERR("解析规则出错:rules:~w  ~w:~w  ~w", [Rules, T, X, erlang:get_stacktrace()]),
            {false, ?LS("解析规则出错")}
    end.

%% @doc 2.3 禁言接口
-spec silent(Roles::list(), Time::integer(), Reason::bitstring(), AdmName::bitstring(), IsNotice::0..1) -> {true, bitstring()} | {false, bitstring()}.
silent(Roles, Time, Reason, AdmName, IsNotice) ->
    case check_role_info(Roles, false, []) of
        {false, Msg} ->
            {false, Msg};
        _ when Time =< 0 ->
            {false, ?LS("禁言出错，时间应该大于0")};
        {ok, RL} ->
            adm_mgr:info({banned, AdmName, Reason, RL, min(date:unixtime() + Time, 2051193600), IsNotice}),
            {true, ?LS("禁言成功")}
    end.

%% @doc 2.5 解除禁言接口
-spec unsilent(Roles::list(), AdmName::bitstring()) -> {true, bitstring()} | {false, bitstring()}.
unsilent(Roles, AdmName) ->
    case check_role_info(Roles, false, []) of
        {false, Reason} ->
            {false, Reason};
        {ok, RL} ->
            adm_mgr:info({banned, AdmName, ?LS("解除禁言"), RL, 0, ?false}),
            {true, ?LS("解除禁言成功")}
    end.

%% @doc 2.4 封号接口
-spec lock(Roles::list(), Time::integer(), Reason::bitstring(), AdmName::bitstring()) -> {true, bitstring()} | {false, bitstring()}.
lock(Roles, Time, Reason, AdmName) ->
    case check_role_info(Roles, false, []) of
        {false, Msg} ->
            {false, Msg};
        _ when Time =< 0 ->
            {false, ?LS("封号出错，时间应该大于0")};
        {ok, RL} ->
            ?INFO("lock===~w==>time:~w reason:~ts", [Roles, Time, Reason]),
            adm_mgr:info({interdict, AdmName, Reason, RL, min(date:unixtime() + Time, 2051193600)}),
            {true, ?LS("封号成功")}
    end.

%% @doc 2.6 解除封号接口
-spec unlock(Roles::list(), AdmName::bitstring()) -> {true, bitstring()} | {false, bitstring()}.
unlock(Roles, AdmName) ->
    case check_role_info(Roles, false, []) of
        {false, Reason} ->
            {false, Reason};
        {ok, RL} ->
            adm_mgr:info({interdict, AdmName, ?LS("解除封号"), RL, 0}),
            {true, ?LS("解除封号成功")}
    end.

%% @doc 2.7 设置称号 Label(0:普通 1:GM 2:新手指导员)
-spec adm_set_title(Roles::list(), Label::0..2) -> {true, bitstring()} | {false, bitstring()}.
adm_set_title(Roles, Label) ->
    case check_role_info(Roles, false, []) of
        {false, Reason} ->
            {false, Reason};
        {ok, RL} ->
            adm_mgr:info({set_capacity, RL, Label}),
            {true, ?LS("设置成功")}
    end.

%% @doc 2.8 改名接口
-spec adm_rename(IdOrName::integer()|bitstring(), Platform::bitstring(), ZoneId::integer(), NewName::bitstring()) -> {true, bitstring()} | {false, bitstring()}.
adm_rename(IdOrName, Platform, ZoneId, NewName) ->
    case check_role_info([{IdOrName, Platform, ZoneId}], false, []) of
        {false, Reason} ->
            {false, Reason};
        {ok, [RoleId]} ->
            adm_mgr:info({set_name, RoleId, NewName}),
            {true, ?LS("改名成功")}
    end.

%% @doc 2.9 充值接口
-spec pay(IdOrName::integer()|bitstring(), RoleType::1..2, Platform::bitstring(), ZoneId::integer(), OrderId::bitstring(), Amount::float(), CurrencyType::bitstring(), Category::integer(), Ext::bitstring()) -> {true, bitstring()} | {false, bitstring()}.
pay(IdOrName, RoleType, Platform, ZoneId, OrderId, Amount, CurrencyType, Category, Ext) ->
    SrvId = util:fbin("~s_~w", [Platform, ZoneId]),
    Sql =
    case RoleType of
        1 -> "select rid, name, account, channel from role where srv_id=? and name=?";
        _ -> "select rid, name, account, channel from role where srv_id=? and rid=?"
    end,
    case db:get_row(Sql, [SrvId, IdOrName]) of
        {ok, [Rid, Name, Account, Channel0]} ->
            try
                {L} =  ejson:decode(Ext),
                ?INFO("~ts==~w===~w", [OrderId, Amount, L]),
                {_, PayChannel0} = lists:keyfind(<<"pay_channel">>, 1, L),
                PayChannel = case PayChannel0 of
                    null -> <<"unknown">>;
                    "" -> <<"unknown">>;
                    _ -> PayChannel0 
                end,
                Channel = list_util:keyfind(<<"channel">>, L, Channel0),
                {_, PackageId0} = lists:keyfind(<<"package_id">>, 1, L),
                {_, PackageName} = lists:keyfind(<<"package_name">>, 1, L),
                Now = date:unixtime(),
                PackageId = case charge_data:get(PackageId0) of
                    %% #charge_data{val = Money} when Money /= Amount -> false;  %% 可能中途值被改 则默认为自定义充值
                    #charge_data{val = Money} when Money /= Amount -> 0;  %% 可能中途值被改 则默认为自定义充值
                    #charge_data{} -> PackageId0;
                    _ -> 0
                end,
                Gold = 0,
                case PackageId of 
                    false ->
                        {false, ?LS("订单异常")};
                    _ ->
                        case db:execute("insert into mod_charge (sn, gold, money, category, currency_type, account, rid, srv_id, name, package_id, package_name, pay_channel, channel, ctime) values(?,?,?,?,?,?,?,?,?,?,?,?,?,?)", [OrderId, Gold, Amount, Category, CurrencyType, Account, Rid, SrvId, Name, PackageId, PackageName, PayChannel, Channel, Now]) of
                            {ok, _} ->
                                charge:notice(Rid, SrvId, OrderId),
                                {true, ?LS("处理成功")};
                            {error, [$D,$u,$p,$l,$i,$c,$a,$t,$e | _]} ->
                                {false, "ORDER_EXISTS"};
                            _Err ->
                                ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("订单入库失败"), util:fbin(?LS("订单[~ts]入库处理失败，需马上上线查看服务器状态"), [OrderId]), _Err),
                                ?ERR("订单[~ts]入库失败:~w", [OrderId, _Err]),
                                {false, ?LS("入库失败")}
                        end
                end
            catch
                T:X ->
                    ?ERR("解析json出错:~w  ~w:~w:~w", [Ext, T, X, erlang:get_stacktrace()]),
                    {false, ?LS("解析JSON出错")}
            end;
        _ ->
            {false, ?LS("角色信息不存在")}
    end.

%% @doc 2.12 举报功能通知接口
-spec adm_report_shield(Platform::bitstring(), ZoneId::integer(), Extend::bitstring(), ActionType::integer()) -> {true, bitstring()}.
adm_report_shield(Platform, ZoneId, Extend, 1) ->
    try
        {L} =  ejson:decode(Extend),
        {_, Id} = lists:keyfind(<<"rid">>, 1, L),
        {_, Name} = list_util:keyfind(<<"name">>, 1, L, <<"未知"/utf8>>),
        {_, AdminName} = lists:keyfind(<<"admin_name">>, 1, L),
        SrvId = util:fbin("~s_~w", [Platform, ZoneId]),
        log:save(report, {#{id => Id, srv_id => SrvId, name => Name}, util:fbin("~ts通过举报接口禁言~ts 2小时", [AdminName, Name])}),
        silent([{Id, Platform, ZoneId}], ?hour_s(2), ?T("通过举报接口禁言"), AdminName, 0)
    catch
        T:X ->
            ?ERR("解析json出错:~w  ~w:~w:~w", [Extend, T, X, erlang:get_stacktrace()]),
            {false, ?LS("解析JSON出错")}
    end;
adm_report_shield(Platform, ZoneId, Extend, 2) ->
    try
        {L} =  ejson:decode(Extend),
        {_, Id} = lists:keyfind(<<"rid">>, 1, L),
        {_, Name} = list_util:keyfind(<<"name">>, 1, L, <<"未知"/utf8>>),
        {_, AdminName} = lists:keyfind(<<"admin_name">>, 1, L),
        SrvId = util:fbin("~s_~w", [Platform, ZoneId]),
        log:save(report, {#{id => Id, srv_id => SrvId, name => Name}, util:fbin("~ts通过举报接口封号~ts 1天", [AdminName, Name])}),
        lock([{Id, Platform, ZoneId}], ?day_s(1), ?T("通过举报接口封禁"), AdminName)
    catch
        T:X ->
            ?ERR("解析json出错:~w  ~w:~w:~w", [Extend, T, X, erlang:get_stacktrace()]),
            {false, ?LS("解析JSON出错")}
    end;
adm_report_shield(_Platform, _ZoneId, _Extend, 3) ->
    {true, ?LS("什么都不干")}.

%% @doc 2.13 反馈回复接口
-spec feedback_reply(Platform::bitstring(), ZoneId::integer(), Rid::integer(), _Extend::bitstring(), Content::bitstring(), UniqueId::integer()) -> {true, bitstring()} | {false, bitstring()}.
feedback_reply(Platform, ZoneId, Rid, Extend, Content, _UniqueId) ->
    case check_role_info([{Rid, Platform, ZoneId}], false, []) of
        {false, Reason} ->
            ?ERR("反馈回复失败【~w】", [Rid]),
            {false, Reason};
        {ok, RL = [RoleId | _]} ->
            ?INFO("管理员发送回复邮件 roles:~w items:~w Extend:~w", [RL, Content, Extend]),
            {struct, L} = json:decode(Extend),
            {_, FeedbackId} = lists:keyfind(<<"order_id">>, 1, L),
            case feedback_mgr:get_log_info(RoleId, FeedbackId) of
                undefined -> {false, ?LS("参数错误，找不到该反馈信息")};
                _ ->
                    feedback_mgr:info({new_answer, RoleId, FeedbackId, Content}),
                    {true, ?LS("发送成功")}
            end
    end.
%%    case check_role_info([{Rid, Platform, ZoneId}], false, []) of
%%        {false, Reason} ->
%%            ?ERR("反馈回复失败【~w】", [Rid]),
%%            {false, Reason};
%%        {ok, RL} ->
%%            ?INFO("管理员发送回复邮件 roles:~w items:~w", [RL, Content]),
%%            Now = date:unixtime(),
%%            mail:send(RL, {?T("回复反馈"), Content, [], [], ?mail_remark_feedback, Now + ?day_s(2), Now, UniqueId}),
%%            {true, ?LS("发送成功")}
%%    end.

%% @doc 3.1 公告同步
-spec sync_scroll(bitstring()) -> {true, bitstring()} | {false, bitstring()}.
sync_scroll(JsonStr) ->
    try
        {L} =  ejson:decode(JsonStr),
        {_, Id} = lists:keyfind(<<"id">>, 1, L),
        {_, Type} = lists:keyfind(<<"type">>, 1, L),
        {_, Content} = lists:keyfind(<<"content">>, 1, L),
        {_, Switch} = lists:keyfind(<<"play_switch">>, 1, L),
        {_, Sort} = lists:keyfind(<<"sort">>, 1, L),
        {_, Interval} = lists:keyfind(<<"interval">>, 1, L),
        {_, ST} = lists:keyfind(<<"valid_time_st">>, 1, L),
        {_, ET} = lists:keyfind(<<"valid_time_ed">>, 1, L),
        ChannelNames = format_channels(L),
        db:execute("replace into mod_notice (id,type,position,content,is_play,sort,time_interval,st,et,channel) values(?,?,?,?,?,?,?,?,?,?)", [Id,Type,Type,Content,Switch,Sort,Interval,ST,ET,util:term_to_string(ChannelNames)]),
        notice_mgr:info(load_notice),
        {true, ?LS("同步成功")}
    catch
        T:X ->
            ?ERR("解析json出错:~w  ~w:~w:~w", [JsonStr, T, X, erlang:get_stacktrace()]),
            {false, ?LS("解析JSON出错")}
    end.

%% @doc 3.2 通知同步
-spec sync_board(bitstring()) -> {true, bitstring()} | {false, bitstring()}.
sync_board(JsonStr) ->
    try
        {struct, L} = json:decode(JsonStr),
        {_, Id} = lists:keyfind(<<"id">>, 1, L),
        {_, Type} = lists:keyfind(<<"type">>, 1, L),
        {_, Title} = lists:keyfind(<<"title">>, 1, L),
        {_, Summary} = lists:keyfind(<<"summary">>, 1, L),
        {_, Content} = lists:keyfind(<<"content">>, 1, L),
        {_, Sort} = lists:keyfind(<<"sort">>, 1, L),
        {_, Lev} = lists:keyfind(<<"lv">>, 1, L),
        {_, ST0} = lists:keyfind(<<"valid_time_st">>, 1, L),
        {_, ET} = lists:keyfind(<<"valid_time_ed">>, 1, L),
        ChannelNames = format_channels(L),
        ST = util:if_true(Type =:= 2, ST0 - 86400, ST0),
        ?INFO("===id=~w, type=~w title=~ts summary=~ts content=~ts lev=~w st=~w et=~w", [Id, Type, Title, Summary, Content, Lev, ST, ET]),
        case Type =< 2 of
            true ->
                db:execute("delete from sys_notice_board where type in (1, 2)");
            _ ->
                Board = #notice_board{id = Id, type = Type, title = Title, summary = Summary, content = Content, sort = Sort, lev = Lev, start_time = ST, end_time = ET, channel = ChannelNames},
                ets:insert(notice_board, Board),
                notice_board:board(Id)
        end,
        db:execute("replace into sys_notice_board (id, type, title, summary, content, sort, lev, start_time, end_time,channel) values(?,?,?,?,?,?,?,?,?,?)", [Id, Type, Title, Summary, Content, Sort, Lev, ST, ET, util:term_to_string(ChannelNames)]),
        {true, ?LS("同步完成")}
    catch
        T:X ->
            ?ERR("解析json出错:~w  ~w:~w:~w", [JsonStr, T, X, erlang:get_stacktrace()]),
            {false, ?LS("解析JSON出错")}
    end.

%% @doc 3.3 IP白名单同步
-spec sync_ip_white_list(bitstring()) -> {true, bitstring()} | {false, bitstring()}.
sync_ip_white_list(JsonStr) ->
    try
        {L} =  ejson:decode(JsonStr),
        {_, Id} = lists:keyfind(<<"id">>, 1, L),
        {_, Status} = lists:keyfind(<<"status">>, 1, L),
        {_, Ip} = lists:keyfind(<<"ip">>, 1, L),
        {_, Reason} = lists:keyfind(<<"reason">>, 1, L),
        db:execute("replace into mod_white_ip (id, status, ip, reason) values(?,?,?,?)", [Id, Status, Ip, Reason]),
        ip_mgr:reload_white(),
        {true, ?LS("同步完成")}
    catch
        T:X ->
            ?ERR("解析json出错:~w  ~w:~w:~w", [JsonStr, T, X, erlang:get_stacktrace()]),
            {false, ?LS("解析JSON出错")}
    end.

%% @doc 3.4 活动配置同步
-spec sync_activity_config(bitstring()) -> {true, bitstring()} | {false, bitstring()}.
sync_activity_config(JsonStr) ->
    try
        {L} =  ejson:decode(JsonStr),
        ?INFO("json======>~w", [L]),
        {_, {L1}} = lists:keyfind(<<"total">>, 1, L),
        {_, Id} = lists:keyfind(<<"id">>, 1, L1),
        {_, Name} = lists:keyfind(<<"name">>, 1, L1),
        {_, IconId} = lists:keyfind(<<"icon_id">>, 1, L1),
        {_, CliWordType} = lists:keyfind(<<"cli_word_type">>, 1, L1),
        {_, StartTime} = lists:keyfind(<<"start_time">>, 1, L1),
        {_, EndTime} = lists:keyfind(<<"end_time">>, 1, L1),
        {_, Status} = lists:keyfind(<<"status">>, 1, L1),
        {_, Title} = lists:keyfind(<<"title">>, 1, L1),
        {_, OpenDay} = lists:keyfind(<<"open_day">>, 1, L1),
        {_, MergeDay} = lists:keyfind(<<"merge_day">>, 1, L1),
        {_, IsShow} = lists:keyfind(<<"is_show">>, 1, L1),
        {_, _SonNum} = lists:keyfind(<<"son_num">>, 1, L1),
        {_, L2} = lists:keyfind(<<"child">>, 1, L),
        Fun =
        fun({L3}) ->
                {_, Id1} = lists:keyfind(<<"id">>, 1, L3),
                {_, Bid} = lists:keyfind(<<"bid">>, 1, L3),
                {_, TotalId1} = lists:keyfind(<<"total_id">>, 1, L3),
                {_, StartTime1} = lists:keyfind(<<"start_time">>, 1, L3),
                {_, EndTime1} = lists:keyfind(<<"end_time">>, 1, L3),
                {_, Title1} = lists:keyfind(<<"title">>, 1, L3),
                {_, Title2} = lists:keyfind(<<"title2">>, 1, L3),
                {_, Ico1} = lists:keyfind(<<"ico">>, 1, L3),
                {_, TypeIcon1} = lists:keyfind(<<"type_icon">>, 1, L3),
                {_, TopBanner1} = lists:keyfind(<<"top_banner">>, 1, L3),
                {_, RuleStr1} = lists:keyfind(<<"rule_str">>, 1, L3),
                {_, TimeStr1} = lists:keyfind(<<"time_str">>, 1, L3),
                {_, BottomAlert1} = lists:keyfind(<<"bottom_alert">>, 1, L3),
                {_, SortVal1} = lists:keyfind(<<"sort_val">>, 1, L3),
                {_, Reward1} = lists:keyfind(<<"reward">>, 1, L3),
                {_, RewardTitle1} = lists:keyfind(<<"reward_title">>, 1, L3),
                {_, ItemEffect1} = lists:keyfind(<<"item_effect">>, 1, L3),
                {_, Status1} = lists:keyfind(<<"status">>, 1, L3),
                {_, ClientReward1} = lists:keyfind(<<"client_reward">>, 1, L3),
                {_, MailTitle1} = lists:keyfind(<<"mail_title">>, 1, L3),
                {_, MailContent1} = lists:keyfind(<<"mail_content">>, 1, L3),
                {_, PanelType1} = lists:keyfind(<<"panel_type">>, 1, L3),
                {_, StartOpenDay1} = lists:keyfind(<<"start_open_day">>, 1, L3),
                {_, OpenDayMin1} = lists:keyfind(<<"open_day_min">>, 1, L3),
                {_, OpenDayMax1} = lists:keyfind(<<"open_day_max">>, 1, L3),
                {_, ProcessShowReward1} = lists:keyfind(<<"process_show_reward">>, 1, L3),
                [Id1, Bid, TotalId1, StartTime1, EndTime1, Title1, Title2, Ico1, TypeIcon1, TopBanner1, RuleStr1, TimeStr1, BottomAlert1, SortVal1, RewardTitle1, Reward1, <<"[",ItemEffect1/binary,"]">>, MailTitle1, MailContent1, PanelType1, StartOpenDay1, ProcessShowReward1, Status1, OpenDayMin1, OpenDayMax1, ClientReward1]
        end,
        L4 = [Fun(I) || I <- L2],
        db:batch_replace(mod_holiday_total, [id, name, icon_id, start_time, end_time, status, title, cli_word_type, open_day, merge_day, is_show], [[Id, Name, IconId, StartTime, EndTime, Status, Title, CliWordType, OpenDay, MergeDay, IsShow]]),
        db:batch_replace(mod_holiday_son, [camp_id, bid, total_id, start_time, end_time, title, title2, ico, type_ico, top_banner, rule_str, time_str, bottom_alert, sort_val, reward_title, reward, item_effect, mail_subject, mail_content, panel_type, start_open_day, process_show_reward, status, open_day_min, open_day_max, cli_reward], L4),
        holiday_mgr:reload(),
        {true, ?LS("同步成功")}
    catch
        T:X ->
            ?ERR("解析json出错:~w  ~w:~w:~w", [JsonStr, T, X, erlang:get_stacktrace()]),
            {false, ?LS("解析JSON出错")}
    end.

%% @doc 3.5 同步问题答卷
-spec sync_questionnaire(bitstring()) -> {true, bitstring()} | {false, bitstring()}.
sync_questionnaire(JsonStr) ->
    try
        {L0} =  ejson:decode(JsonStr),
        ?INFO("json======>~w", [L0]),
        {_, {L}} = lists:keyfind(<<"total">>, 1, L0),
        {_, Id} = lists:keyfind(<<"quest_id">>, 1, L),
        {_, Title} = lists:keyfind(<<"quest_title">>, 1, L),
        {_, Status} = lists:keyfind(<<"quest_type">>, 1, L),
        {_, Memo} = lists:keyfind(<<"memo">>, 1, L),
        {_, StartTime} = lists:keyfind(<<"start_time">>, 1, L),
        {_, EndTime} = lists:keyfind(<<"end_time">>, 1, L),
        {_, RewardContent0} = lists:keyfind(<<"items">>, 1, L),
        {_, MinLv} = lists:keyfind(<<"min_lv">>, 1, L),
        {_, MaxLv} = lists:keyfind(<<"max_lv">>, 1, L),
        {_, RechargeMin} = lists:keyfind(<<"recharge_min">>, 1, L),
        {_, RechargeMax} = lists:keyfind(<<"recharge_max">>, 1, L),
        {_, L1} = lists:keyfind(<<"chlid">>, 1, L0),
        RewardContent = util:term_to_string([list_to_tuple(I) || I <- RewardContent0]),
        Fun =
        fun({L2}) ->
                {_, Id1} = lists:keyfind(<<"id">>, 1, L2),
                {_, Title1} = lists:keyfind(<<"title">>, 1, L2),
                {_, Sort} = lists:keyfind(<<"sort">>, 1, L2),
                {_, TopicType} = lists:keyfind(<<"topic_type">>, 1, L2),
                {_, SpecificType} = lists:keyfind(<<"specific_type">>, 1, L2),
                {_, Must} = lists:keyfind(<<"must">>, 1, L2),
                {_, Option} = lists:keyfind(<<"option">>, 1, L2),
                {_, Jump} = lists:keyfind(<<"jump">>, 1, L2),
                {_, Topic} = lists:keyfind(<<"topic">>, 1, L2),
                {_, OptionList} = lists:keyfind(<<"option_list">>, 1, L2),
                [Id1, Id, Sort, TopicType, SpecificType, Must, Option, Jump, Topic, OptionList, Title1]
        end,
        L3 = [Fun(I) || I <- L1],
        db:execute("delete from mod_questionnaire where quest_id=?", [Id]),
        db:execute("replace into mod_questionnaire (quest_id, quest_title, quest_status, memo, guide, welcome, mail_title, mail_content, reward_content, min_lv, max_lv, recharge_min, recharge_max, start_time, end_time) values(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)", [Id, Title, Status, Memo, 0, 0, <<>>, <<>>, RewardContent, MinLv, MaxLv, RechargeMin, RechargeMax, StartTime, EndTime]),
        db:execute("delete from mod_questionnaire_son where quest_id=?", [Id]),
        db:batch_replace(mod_questionnaire_son, [id, quest_id, sort, topic_type, specific_type, must, options, jump, topic, option_list, title], L3),
        questionnaire_mgr:reload(),
        {true, ?LS("同步问卷配置成功")}
    catch
        T:X ->
            ?ERR("解析json出错:~w  ~w:~w:~w", [JsonStr, T, X, erlang:get_stacktrace()]),
            {false, ?LS("解析JSON出错")}
    end.

%% @doc 3.6 VIP专属客服规则同步接口
-spec sync_vip_exclusive(JsonStr::bitstring()) -> {true, bitstring()} | {false, bitstring()}.
sync_vip_exclusive(JsonStr) ->
    try
        {L} = ejson:decode(JsonStr),
        {_, Id} = lists:keyfind(<<"rule_id">>, 1, L),
        {_, Name} = lists:keyfind(<<"rule_name">>, 1, L),
        {_, Status} = lists:keyfind(<<"rule_status">>, 1, L),
        {_, Money} = lists:keyfind(<<"money">>, 1, L),
        {_, ChannelNames} = lists:keyfind(<<"channel_names">>, 1, L),
        {_, StartTime} = lists:keyfind(<<"eff_time">>, 1, L),
        {_, EndTime} = lists:keyfind(<<"fail_time">>, 1, L),
        {_, Contact} = lists:keyfind(<<"contact">>, 1, L),
        db:execute("replace mod_vip_exclusive(id, name, status, money, channel_names, start_time, end_time, contact) values(?,?,?,?,?,?,?,?)", [Id, Name, Status, Money, ChannelNames, StartTime, EndTime, Contact]),
        {true, ?LS("同步完成")}
    catch
        T:X ->
            ?ERR("解析json出错:~w  ~w:~w:~w", [JsonStr, T, X, erlang:get_stacktrace()]),
            {false, ?LS("解析JSON出错")}
    end.

%% @doc 自充值数据处理
-spec sync_self_charge_account(JsonStr::bitstring()) -> {true, bitstring()} | {false, bitstring()}.
sync_self_charge_account(JsonStr) ->
    try
        {L} = ejson:decode(JsonStr),
        {_, Id} = lists:keyfind(<<"id">>, 1, L),
        {_, Status} = lists:keyfind(<<"status">>, 1, L),
        {_, Account} = lists:keyfind(<<"account">>, 1, L),
        case Status of
            0 -> ets:delete(self_charge_account, Account);
            _ -> ets:insert(self_charge_account, {Account, Status})
        end,
        db:batch_replace(mod_self_charge, [id, status, account], [[Id, Status, Account]]),
        Fun = fun(R = #role{misc = Misc}) ->
                      {ok, R#role{misc = Misc#role_misc{self_charge = Status}}}
        end,
        [role:apply(async, RolePid, {Fun}) || #role_online{pid = RolePid} <- ets:match_object(role_online, #role_online{account = Account, _='_'})],
        {true, ?LS("同步完成")}
    catch
        T:X ->
            ?ERR("解析json出错:~w  ~w:~w:~w", [JsonStr, T, X, erlang:get_stacktrace()]),
            {false, ?LS("解析JSON出错")}
    end.

%% @doc 3.8 屏蔽词同步接口
-spec sync_shield_thesaurus(JsonStr::bitstring()) -> {true, bitstring()} | {false, bitstring()}.
sync_shield_thesaurus(JsonStr) ->
    try
        L = json:decode(JsonStr),
        Fun = fun({struct, L0}) ->
            {_, Id} = lists:keyfind(<<"id">>, 1, L0),
            {_, Content} = lists:keyfind(<<"shield">>, 1, L0),
            {_, Type} = lists:keyfind(<<"tag">>, 1, L0),
            {_, Status} = lists:keyfind(<<"type">>, 1, L0),
            [Id, Type, Content, Status]
        end,
        L1 = [Fun(I) || I <- L],
        %% db:execute("truncate mod_keywords"),
        db:batch_replace(mod_keywords, [id, type, content, status], L1),
        keyword:reload_ad(),
        {true, ?LS("同步完成")}
    catch
        T:X ->
            ?ERR("解析json出错:~w  ~w:~w:~w", [JsonStr, T, X, erlang:get_stacktrace()]),
            {false, ?LS("解析JSON出错")}
    end.

%% @doc 3.9 IP黑名单同步
-spec sync_ip_blockade(bitstring()) -> {true, bitstring()} | {false, bitstring()}.
sync_ip_blockade(JsonStr) ->
    ?INFO("sync_ip_blockade==~w", [JsonStr]),
    try
        {L} =  ejson:decode(JsonStr),
        {_, Id} = lists:keyfind(<<"id">>, 1, L),
        {_, Status} = lists:keyfind(<<"status">>, 1, L),
        {_, Ip} = lists:keyfind(<<"ip">>, 1, L),
        {_, Reason} = lists:keyfind(<<"reason">>, 1, L),
        db:execute("replace into mod_black_ip (id, status, ip, reason) values(?,?,?,?)", [Id, Status, Ip, Reason]),
        ip_mgr:reload_block(),
        {true, ?LS("同步完成")}
    catch
        T:X ->
            ?ERR("解析json出错:~w  ~w:~w:~w", [JsonStr, T, X, erlang:get_stacktrace()]),
            {false, ?LS("解析JSON出错")}
    end.

%% @doc 3.10 账号白名单同步
-spec sync_account_white_list(bitstring()) -> {true, bitstring()} | {false, bitstring()}.
sync_account_white_list(JsonStr) ->
    try
        {L} =  ejson:decode(JsonStr),
        {_, Id} = lists:keyfind(<<"id">>, 1, L),
        {_, Status} = lists:keyfind(<<"status">>, 1, L),
        {_, Account} = lists:keyfind(<<"account">>, 1, L),
        {_, Reason} = lists:keyfind(<<"reason">>, 1, L),
        db:execute("replace into mod_white_acc (id, status, account, reason) values(?,?,?,?)", [Id, Status, Account, Reason]),
        ip_mgr:reload_white_acc(),
        {true, ?LS("同步完成")}
    catch
        T:X ->
            ?ERR("解析json出错:~w  ~w:~w:~w", [JsonStr, T, X, erlang:get_stacktrace()]),
            {false, ?LS("解析JSON出错")}
    end.

%% @doc 3.13 设备黑名单同步
-spec sync_device_black_list(bitstring()) -> {true, bitstring()} | {false, bitstring()}.
sync_device_black_list(JsonStr) ->
    ?INFO("sync_device_black_list==~w", [JsonStr]),
    try
        {L} =  ejson:decode(JsonStr),
        {_, Id} = lists:keyfind(<<"id">>, 1, L),
        {_, Status} = lists:keyfind(<<"status">>, 1, L),
        {_, Type} = lists:keyfind(<<"type">>, 1, L),
        {_, Device} = lists:keyfind(<<"device">>, 1, L),
        {_, Reason} = lists:keyfind(<<"reason">>, 1, L),
        db:execute("replace into mod_black_device (id, status, device, type, reason) values(?,?,?,?,?)", [Id, Status, Device, Type, Reason]),
        ip_mgr:reload_device_black(),
        {true, ?LS("同步完成")}
    catch
        T:X ->
            ?ERR("解析json出错:~w  ~w:~w:~w", [JsonStr, T, X, erlang:get_stacktrace()]),
            {false, ?LS("解析JSON出错")}
    end.

%% @doc 4.1 获取角色基础信息
-spec get_role(Roles::list()) -> {true, bitstring()} | {false, bitstring()}.
get_role(Roles) ->
    case check_role_info(Roles, true, []) of
        {false, Reason} ->
            {false, Reason};
        {ok, RoleIds} when length(RoleIds) =< 200 ->
            Now = date:unixtime(),
            FunL =
            fun({Rid,SrvId}) ->
                    Fun = fun(#role{platform = Platform, zone_id = ZoneId, channel = Channel, account = Account, name = Name, sex = Sex, career = Career, lev = Lev, m_vip = #m_vip{lev = VipLev}, assets = #assets{gold = Gold}, reg_time = RegTime, reg_ip = RegIp, power = Power, link = #link{ip = Ip}, login = #login{login_time = LoginTime}, device_id = DeviceId, getui_cid = GetuiCid, banned_time = BannedTime, interdict_time = InterdictTime}) ->
                                  {ok, {ok, [{platform, Platform}, {no, ZoneId}, {channel, Channel}, {account, Account}, {role_id, Rid}, {role_name, Name}, {sex, log_util:sex_name(Sex)}, {career, log_util:career_name(Career)}, {lv, Lev}, {vip_lv, VipLev}, {gold, Gold}, {reg_time, RegTime}, {reg_ip, RegIp}, {last_login_time, LoginTime}, {last_login_ip, log_util:ipstr(Ip)}, {last_logout_time, LoginTime}, {device_id, DeviceId}, {device_type, <<>>}, {os, <<>>}, {getui_cid, GetuiCid}, {power, Power}, {all_power, Power}, {status, role_status(Now, BannedTime, InterdictTime)}, {online, ?true}]}}
                          end,
                    case role_lib:local_call(by_id, {Rid,SrvId}, {Fun}) of
                        {ok, L} ->
                            {true, {struct, L}};
                        _ ->
                            case db:get_row("select channel, account, name, sex, career, lev, vip_lev, reg_time, reg_ip, login_time, login_ip, logout_time, device_id, getui_cid, power, banned_time, interdict_time from role where rid=? and srv_id=?", [Rid, SrvId]) of
                                {ok, [Channel, Account, Name, Sex, Career, Lev, VipLev, RegTime, RegIp, LoginTime, LoginIp, LogoutTime, DeviceId, GetuiCid, Power, BannedTime, InterdictTime]} ->
                                    Gold = 0,
                                    [P, Zid] = string_util:explode(SrvId, "_"),
                                    {true, {struct, [{platform, list_to_binary(P)}, {no, list_to_integer(Zid)}, {channel, Channel}, {account, Account}, {role_id, Rid}, {role_name, Name}, {sex, log_util:sex_name(Sex)}, {career, log_util:career_name(Career)}, {lv, Lev}, {vip_lv, VipLev}, {gold, Gold}, {reg_time, RegTime}, {reg_ip, RegIp}, {last_login_time, LoginTime}, {last_login_ip, LoginIp}, {last_logout_time, LogoutTime}, {device_id, DeviceId}, {device_type, <<>>}, {os, <<>>}, {getui_cid, GetuiCid}, {power, Power}, {all_power, Power}, {status, role_status(Now, BannedTime, InterdictTime)}, {online, ?false}]}};
                                _Err ->
                                    ?ERR("查询角色[~w:~s]失败:~w", [Rid,SrvId,_Err]),
                                    false
                                    %% {true, {struct, [{platform, list_to_binary(P)}, {no, list_to_integer(Zid)}, {role_id, Rid}]}}
                            end
                    end;
               ({false, _RName, _Platform, _ZoneId}) ->
                    false
                    %% {true, {struct, [{platform, Platform}, {no, ZoneId}, {role_name, RName}]}}
            end,
            {true, lists:filtermap(FunL, RoleIds)};
        _ ->
            {false, ?LS("角色信息不符合规则")}
    end.
role_status(Now, BannedTime, InterdictTime) when BannedTime > Now andalso InterdictTime > Now -> 3;
role_status(Now, _BannedTime, InterdictTime) when InterdictTime > Now -> 2;
role_status(Now, BannedTime, _InterdictTime) when BannedTime > Now -> 1;
role_status(_Now, _BannedTime, _InterdictTime) -> 0.

%% @doc 4.2 获取角色基础信息
-spec get_role_list(bitstring()) -> {true, bitstring()} | {false, bitstring()}.
get_role_list(JsonStr) ->
    try
        {_L} =  ejson:decode(JsonStr),
        {false, ?LS("功能未实现")}
    catch
        T:X ->
            ?ERR("解析json出错:~w  ~w:~w:~w", [JsonStr, T, X, erlang:get_stacktrace()]),
            {false, ?LS("解析JSON出错")}
    end.

%% @doc 获取角色拓展信息
get_role_extend(Rid,Platform,ZoneId) ->
    case check_role_info([{Rid,Platform,ZoneId}], true, []) of
        {false, Reason} ->
            {false, Reason};
        {ok, [{Rid, SrvId} | _]} ->
            case get_role_data({Rid, SrvId}) of
                {false, Msg} -> {false, Msg};
                {Assets, PartnerList, GuildBag, Bag} ->
                    {true, {struct,
                        [
                            {assets, {struct, [
                                {title, [?LS("金币"), ?LS("钻石"), ?LS("VIP_EXP"), ?LS("帮贡"), ?LS("竞技场积分"), ?LS("神格"), ?LS("友情点"), ?LS("竞猜积分"), ?LS("天梯积分")
                                ,?LS("英雄经验"),?LS("召唤积分"),?LS("先知结晶"),?LS("远征勋章"),?LS("精英之徽")]},
                                {data, gen_assets_info(Assets)}
                            ]}}
                            ,{partner, {struct, [
                                {title, [?LS("伙伴名"), ?LS("伙伴品质"), ?LS("星级"), ?LS("等级"), ?LS("战力")]},
                                {data, gen_partner_info(PartnerList)}
                            ]}}
                            ,{guild, {struct, [
                                {title, [?LS("工会名"), ?LS("工会等级"), ?LS("入会时间")]},
                                {data, gen_guild_info(GuildBag)}
                            ]}}
                            ,{bag, {struct, [
                                {title, [?LS("道具名"), ?LS("数量"), ?LS("是否绑定")]},
                                {data, gen_bag_info(Bag)}
                            ]}}
                        ]}}
            end;
        _ ->
            {false, ?LS("角色信息不符合规则")}
    end.

%% @doc 5.1. 帮会成员信息接口
-spec adm_guild_member(bitstring(), pos_integer(), pos_integer()) -> {true, list()} | {false, bitstring()}.
adm_guild_member(Platform, ZoneId, Gid) ->
    GSrvId = util:fbin("~s_~w", [Platform, ZoneId]),
    ?INFO("adm_guild_member==srv_id:~s gid:~w", [GSrvId, Gid]),
    case guild_lib:elem({Gid,GSrvId}, #guild.members) of
        {ok, Members} ->
            Fun = fun(#guild_member{id = {Rid, RSrvId}, name = RName, lev = Lev, post = Post, join_time = JoinTime, donate = Donate}) ->
                          [P, Zid] = string_util:explode(RSrvId, "_"),
                          #guild_position{name = PostName} = guild_data:get_position(Post),
                          {struct, [{platform,list_to_binary(P)}, {no, list_to_integer(Zid)}, {role_id, Rid}, {role_name, RName}, {lv, Lev}, {office, PostName}, {dedicate, Donate}, {join_time, JoinTime}, {signature, <<>>}]}
                  end,
            {true, [Fun(I) || I <- Members]};
        _ ->
            {false, ?LS("联盟不存在")}
    end.

%% @doc 5.2. 帮会清除公告接口
-spec adm_guild_clear(bitstring(), pos_integer(), pos_integer()) -> {true, bitstring()} | {false, bitstring()}.
adm_guild_clear(Platform, ZoneId, Gid) ->
    GSrvId = util:fbin("~s_~w", [Platform, ZoneId]),
    ?INFO("adm_guild_clear==srv_id:~s gid:~w", [GSrvId, Gid]),
    Fun = fun(G) ->
                  NewG = G#guild{sign = <<>>},
                  log_http:guild_sync(NewG),
                  {ok, NewG}
          end,
    case guild:apply(async, {Gid, GSrvId}, {Fun}) of
        {error, not_pid} ->
            {false, ?LS("联盟不存在")};
        _ ->
            {true, ?LS("清除成功")}
    end.

%% @doc 5.3. 帮会封锁公告接口
-spec adm_guild_blockade(bitstring(), pos_integer(), pos_integer()) -> {true, bitstring()} | {false, bitstring()}.
adm_guild_blockade(Platform, ZoneId, Gid) ->
    GSrvId = util:fbin("~s_~w", [Platform, ZoneId]),
    ?INFO("adm_guild_blockade==srv_id:~s gid:~w", [GSrvId, Gid]),
    Fun = fun(G) ->
                  NewG = G#guild{lock_time = date:unixtime() + ?day_s(500)},
                  {ok, NewG}
          end,
    case guild:apply(async, {Gid, GSrvId}, {Fun}) of
        {error, not_pid} ->
            {false, ?LS("联盟不存在")};
        _ ->
            {true, ?LS("处理成功")}
    end.

%% @doc 5.4. 帮会解封公告接口
-spec adm_guild_unblock(bitstring(), pos_integer(), pos_integer()) -> {true, bitstring()} | {false, bitstring()}.
adm_guild_unblock(Platform, ZoneId, Gid) ->
    GSrvId = util:fbin("~s_~w", [Platform, ZoneId]),
    ?INFO("adm_guild_unblock==srv_id:~s gid:~w", [GSrvId, Gid]),
    Fun = fun(G) ->
                  NewG = G#guild{lock_time = 0},
                  {ok, NewG}
          end,
    case guild:apply(async, {Gid, GSrvId}, {Fun}) of
        {error, not_pid} ->
            {false, ?LS("联盟不存在")};
        _ ->
            {true, ?LS("处理成功")}
    end.

%% ------------------------
%% @doc 5.5. 帮会解散
%% ------------------------
adm_guild_dismiss(Platform, ZoneId, Gid) ->
    GSrvId = util:fbin("~s_~w", [Platform, ZoneId]),
    ?INFO("adm_guild_dismiss==srv_id:~s gid:~w", [GSrvId, Gid]),
    case guild_handle:check_disband({Gid, GSrvId}) of 
        {false, Reason} ->
            {false, Reason};
        true ->
            Fun = fun(G) ->
                          case guild_handle:do_disband(G) of 
                              {ok, NewG} -> {stop, normal, NewG};
                              _ -> ok 
                          end
                  end,
            case guild:apply(async, {Gid, GSrvId}, {Fun}) of
                {error, not_pid} ->
                    {false, ?LS("联盟不存在")};
                _ ->
                    {true, ?LS("处理成功")}
            end
    end.

%% ------------------------
%% @doc 转移会长
%% ------------------------
adm_guild_transfer(Platform, ZoneId, Gid, Rid, Msg) ->
    GSrvId = util:fbin("~s_~w", [Platform, ZoneId]),
    ?INFO("adm_guild_transfer==srv_id:~s gid:~w rid = ~w msg = ~ts", [GSrvId, Gid, Rid, Msg]),
    case guild:apply(sync, {Gid, GSrvId}, {guild_handle, apply_gm_set_post, [{{Rid, GSrvId}, ?guild_post_leader, Msg}]}) of
        {ok, Msg2} ->
            {true, Msg2};
        {false, Why} ->
            {false, Why}
    end.

%% 联盟接口
adm_guild_action(Platform, ZoneId, Gid, ActionType, Extend) ->
    GSrvId = util:fbin("~s_~w", [Platform, ZoneId]),
    ?INFO("adm_guild_action==srv_id:~s gid:~w action=~w ext=~ts", [GSrvId, Gid, ActionType, Extend]),
    try
        case ActionType of 
            1 -> adm_guild_member(Platform, ZoneId, Gid);
            2 -> adm_guild_clear(Platform, ZoneId, Gid);
            3 -> adm_guild_blockade(Platform, ZoneId, Gid);
            4 -> adm_guild_unblock(Platform, ZoneId, Gid);
            5 -> adm_guild_dismiss(Platform, ZoneId, Gid);
            6 -> 
                {struct, L} = json:decode(Extend),
                {_, Rid} = lists:keyfind(<<"role_id">>, 1, L),
                {_, Msg} = lists:keyfind(<<"memo">>, 1, L),
                adm_guild_transfer(Platform, ZoneId, Gid, Rid, Msg);
            _ ->
                {false, ?LS("接口未实现")} 
        end
    catch
        T:X ->
            ?ERR("解析json出错:~w  ~w:~w:~w", [Extend, T, X, erlang:get_stacktrace()]),
            {false, ?LS("解析JSON出错")}
    end.

%% 伙伴评论接口
adm_comment_action(Platform, ZoneId, CommentId, ActionType, Extend) ->
    SrvId = util:fbin("~s_~w", [Platform, ZoneId]),
    ?INFO("adm_comment_action==srv_id:~s Commentid:~w action=~w ext=~ts", [SrvId, CommentId, ActionType, Extend]),
    try
        {struct, L} = json:decode(Extend),
        {_, Num} = lists:keyfind(<<"like_num">>, 1, L),
        {_, PartnerBid} = lists:keyfind(<<"partner_id">>, 1, L),
        case cluster_lib:cast(center, partner_comment_mgr, cast, [{adm, PartnerBid, CommentId, ActionType, Num}]) of
            true -> ok;
            _ -> {false, ?T("接口未实现")}
        end
    catch
        T:X ->
            ?ERR("解析json出错:~w  ~w:~w:~w", [Extend, T, X, erlang:get_stacktrace()]),
            {false, ?LS("解析JSON出错")}
    end.

%% 伙伴恢复接口(会扣除分解对应的道具)
adm_restore(Restore, Type, RoleId, _UniqueId) ->
    ?INFO("adm_restore==RoleId:~s Type:~w Restore=~w", [RoleId, Type, Restore]),
    try
        {_, [_, BinBid, BinStar, BinBreakLev, BinLev]} = re:run(Restore, "Restore:bid:(.*)</br>star:(.*)</br>break_lev:(.*)</br>lev:(.*)]", [{capture, all, binary}]),
        Bid = binary_to_integer(BinBid),
        Star = binary_to_integer(BinStar),
        BreakLev = binary_to_integer(BinBreakLev),
        Lev = binary_to_integer(BinLev),
        [BinRid, P, BinZid] = string_util:explode(RoleId, "_"),
        Rid = list_to_integer(BinRid),
        Zid = list_to_integer(BinZid),
        SId = util:fbin("~s_~w", [P, Zid]),
        case role_query:pid(by_id, {Rid, SId}) of
            {ok, RolePid} ->
                Fun = fun(R = #role{}) ->
                    case partner_decompose:do_return(R, Bid, Star, BreakLev, Lev) of
                        {ok, NRole} ->
                            {ok, NRole};
                        {false, Msg} ->
                            {false, Msg}
                    end
                end,
                role:apply(async, RolePid, {Fun}),
                {true, ?LS("处理成功,注意查看是否扣除道具成功")};
            _ ->
                {false, ?LS("角色不在线")}
        end
    catch
        T:X ->
            ?ERR("解析json出错:~w  ~w:~w:~w", [Restore, T, X, erlang:get_stacktrace()]),
            {false, ?LS("解析JSON出错")}
    end.

%% 道具恢复/扣除接口
adm_assets_as(Platform, ZoneId, Rid, ItemId, Type, Num) ->
    SrvId = util:fbin("~s_~w", [Platform, ZoneId]),
    ?INFO("adm_assets_as==srv_id:~s Rid:~w ItemId=~w Type=~w Num=~w", [SrvId, Rid, ItemId, Type, Num]),
    try
        RoleId = {Rid, SrvId},
        GL =
        case Type of
            1 ->
                format:val_to_gain([{ItemId, Num}], adm_restore);
            2 ->
                format:val_to_loss([{ItemId, Num}], adm_restore);
            _ ->
                {false, ?LS("接口未实现")}
        end,
        case role_query:pid(by_id, RoleId) of
            {ok, RolePid} ->
                Fun = fun(R = #role{}) ->
                    case role_gain:do_notice(R, GL) of
                        {ok, NRole} ->
                            notice:alert(?T("操作成功")),
                            {ok, NRole};
                        _ERR ->
                            ?INFO("道具恢复/扣除接口失败:~w", [_ERR]),
                            notice:alert(?T("资产操作失败")),
                            {false, ?LS("资产操作失败")}
                    end
                end,
                role:apply(async, RolePid, {Fun}),
                {true, ?LS("处理成功")};
            _ -> {false, ?LS("角色不在线")}
        end
    catch
        T:X ->
            ?ERR("解析json出错:~w  ~w:~w:~w", [{Platform, ZoneId, Rid, ItemId, Type, Num}, T, X, erlang:get_stacktrace()]),
            {false, ?LS("解析JSON出错")}
    end.

%% @doc 检查角色信息
check_role_info([], _Flag, L) ->
    {ok, L};
check_role_info([[Rid, Platform, ZoneId] | T], Flag, L) ->
    check_role_info([{Rid, Platform, ZoneId} | T], Flag, L);
check_role_info([{Rid,Platform,ZoneId} | T], Flag = check_id, L) when is_integer(Rid) andalso is_binary(Platform) andalso is_integer(ZoneId) ->
    SrvId = util:fbin("~s_~w", [Platform, ZoneId]),
    case role_query:local_index(by_id, Rid, SrvId) of
        {ok, #id_index{id = {Rid, _}}} ->
            check_role_info(T, Flag, [{Rid, SrvId} | L]);
        _ ->
            case db:get_one("select rid from role where rid = ? and srv_id = ?", [Rid, SrvId]) of
                {ok, Rid} when is_integer(Rid) ->
                    check_role_info(T, Flag, [{Rid, SrvId} | L]);
                _ when Flag =:= check_id ->
                    check_role_info(T, Flag, [{false, Rid, Platform, ZoneId} | L]);
                _ ->
                    {false, util:fbin("角色id[~w]不存在", [Rid])}
            end
    end;
check_role_info([{Rid,Platform,ZoneId} | T], Flag, L) when is_integer(Rid) andalso is_binary(Platform) andalso is_integer(ZoneId) ->
    SrvId = util:fbin("~s_~w", [Platform, ZoneId]),
    check_role_info(T, Flag, [{Rid, SrvId} | L]);
check_role_info([{RName,Platform,ZoneId} | T], Flag, L) when is_bitstring(RName) andalso is_binary(Platform) andalso is_integer(ZoneId) ->
    SrvId = util:fbin("~s_~w", [Platform, ZoneId]),
    case role_query:local_index(by_name, RName, SrvId) of
        {ok, #name_index{id = {Rid, _}}} ->
            check_role_info(T, Flag, [{Rid, SrvId} | L]);
        _ ->
            case db:get_one("select rid from role where name = ?", [RName]) of
                {ok, Rid} when is_integer(Rid) ->
                    check_role_info(T, Flag, [{Rid, SrvId} | L]);
                _ when Flag =:= true ->
                    check_role_info(T, Flag, [{false, RName, Platform, ZoneId} | L]);
                _ ->
                    {false, util:fbin("角色[~ts]不存在", [RName])}
            end
    end;
check_role_info(I, _Flag, _L) ->
    ?ERR("role_info_error===~w", [I]),
    {false, ?LS("角色信息格式不正确")}.

%% 格式化渠道列表
format_channels(L) ->
    ChannelNamesStr = util:to_list(list_util:keyfind(<<"channel_names">>, L, <<>>)),
    ChannelNames = string:tokens(ChannelNamesStr, ","),
    [list_to_binary(S) || S <- ChannelNames].

%% @doc 获取角色的详细信息
get_role_info(Roles) ->
    case check_role_info(Roles, true, []) of
        {false, Reason} ->
            {false, Reason};
        {ok, [{Rid, SrvId} | _]} ->
            case get_role_data({Rid, SrvId}) of
                {false, Msg} -> {false, Msg};
                {Assets, PartnerList, GuildBag, Bag} ->
                    {true, {struct,
                        [
                            {assets, gen_assets_info(Assets)}
                            ,{partner, gen_partner_info(PartnerList)}
                            ,{guild, gen_guild_info(GuildBag)}
                            ,{title, []}
                            ,{bag, gen_bag_info(Bag)}
                        ]}}
            end;
        _ ->
            {false, ?LS("角色信息不符合规则")}
    end.

%% @doc 获取角色周报信息
get_role_weekly_info(Rid, Platform, ZoneId) ->
    case check_role_info([[Rid, Platform, ZoneId]], check_id, []) of
        {false, Reason} ->
            {false, Reason};
        {ok, [{Rid, SrvId} | _]} ->
            case role_weekly_mgr:call({get_role_weekly, {Rid, SrvId}}) of
                {false, Msg} ->
                    {false, Msg};
                {StartTime, EndTime, FaceId, Name, Lev, Power, TagList, MaxStarPartners, MostUsedPartners, GetPartnerNum,
                 RankList, GetGold, GetHigh, GetCrystal, LoginDay, AveTime, ExpireTime, Flag} ->
                    {true, {struct,
                        [
                            {start_time, StartTime}
                            ,{end_time, EndTime}
                            ,{face_id, FaceId}
                            ,{name, Name}
                            ,{lev, Lev}
                            ,{power, Power}
                            ,{tag_id_list, [Tag || Tag <- TagList]}
                            ,{max_star_partner, [[Star, Num] ||{Star, Num} <- MaxStarPartners]}
                            ,{most_used_partner, [[PBid, CampType, SkinId] || {PBid, CampType, SkinId} <- MostUsedPartners]}
                            ,{get_partner_num, GetPartnerNum}
                            ,{rank_list, [[PlayName, Type, Rank, Percent] || {PlayName, Type, Rank, Percent}<- RankList]}
                            ,{get_gold, GetGold}
                            ,{get_high, GetHigh}
                            ,{get_crystal, GetCrystal}
                            ,{login_day, LoginDay}
                            ,{ave_time, AveTime}
                            ,{package_flag, Flag}
                            ,{expire_time, ExpireTime}
                        ]}};
                _ ->
                    {false, ?LS("请求超时")}
            end;
        _ ->
            {false, ?LS("角色信息不符合规则")}
    end.

%% @doc 发送周报分享奖励
send_role_weekly_share_award(Rid, Platform, ZoneId) ->
    case check_role_info([[Rid, Platform, ZoneId]], check_id, []) of
        {false, Reason} ->
            {false, Reason};
        {ok, [{Rid, SrvId} | _]} ->
            case role_weekly_mgr:call({send_weekly_share_award, {Rid, SrvId}}) of
                {false, Msg} ->
                    {false, Msg};
                ok ->
                    {true, ?LS("奖励发送成功")};
                _ ->
                    {false, ?LS("请求超时")}
            end;
        _ ->
            {false, ?LS("角色信息不符合规则")}
    end.

%% @doc 发送嘉年华分享奖励
send_role_carnival_share_award(Rid, Platform, ZoneId) ->
    case check_role_info([[Rid, Platform, ZoneId]], check_id, []) of
        {false, Reason} ->
            {false, Reason};
        {ok, [{Rid, SrvId} | _]} ->
            case role_weekly_mgr:call({send_carnival_share_award, {Rid, SrvId}}) of
                {false, Msg} ->
                    {false, Msg};
                ok ->
                    {true, ?LS("奖励发送成功")};
                _ ->
                    {false, ?LS("请求超时")}
            end;
        _ ->
            {false, ?LS("角色信息不符合规则")}
    end.


%% @doc 5.5 防沉迷同步
-spec sync_adult_config(bitstring()) -> {true, bitstring()} | {false, bitstring()}.
sync_adult_config(JsonStr) ->
    try
        {L} =  ejson:decode(JsonStr),
        ?INFO("adult json======>~w", [L]),
        {_, Platform} = lists:keyfind(<<"platform">>, 1, L),
%%        {_, ChnlReg} = lists:keyfind(<<"channel_reg">>, 1, L),
        ChnlReg = list_util:keyfind(<<"channel_reg">>, L, 0),
        {_, CanCharge} = lists:keyfind(<<"can_charge">>, 1, L),
        {_, IsNonage} = lists:keyfind(<<"is_nonage">>, 1, L),
        {_, ChargeLimit} = lists:keyfind(<<"charge_limit">>, 1, L),
        {_, IsWallow} = lists:keyfind(<<"is_wallow">>, 1, L),
        {_, DownSec} = lists:keyfind(<<"down_sec">>, 1, L),
        {_, IsShowPlone} = lists:keyfind(<<"is_show_phone">>, 1, L),
        {_, IsMail} = lists:keyfind(<<"is_mail">>, 1, L),
        {_, ShowInfo} = lists:keyfind(<<"show_info">>, 1, L),
        {_, IsMidExp} = lists:keyfind(<<"is_mid_exp">>, 1, L),
%%        {_, IsLev60} = lists:keyfind(<<"is_lev_60">>, 1, L),
        IsLev60 = list_util:keyfind(<<"is_lev_60">>, L, ?false),
        {_, IsNeedCheck} = lists:keyfind(<<"is_need_check">>, 1, L),
        Cols = [id, platform, channel_reg, can_charge, is_nonage, charge_limit, is_wallow, down_sec, is_show_phone, is_mail, show_info, is_mid_exp, is_lev_60, is_need_check],
        Values = [1, Platform, ChnlReg, CanCharge, IsNonage, ChargeLimit, IsWallow, DownSec, IsShowPlone, IsMail, ShowInfo, IsMidExp, IsLev60, IsNeedCheck],
        db:batch_replace(role_auth_adult, Cols, [Values]),
        role_auth:reload_adult_cfg(),
        {true, ?LS("同步成功")}
    catch
        T:X ->
            ?ERR("解析json出错:~w  ~w:~w:~w", [JsonStr, T, X, erlang:get_stacktrace()]),
            {false, ?LS("解析JSON出错")}
    end.

%% -----------------------------------------------
%% @doc 发送礼物
%% -----------------------------------------------
send_gift(Data) ->
    ?try_do_begin
    case json:decode(Data) of
        {struct, Args} ->
            {_, RoleInfo} = list_util:keyfind(<<"roles">>, 1, Args, {<<"roles">>, []}),
            case check_role_info(RoleInfo, false, []) of 
                {false, Reason} ->
                    {false, Reason};
                {ok, [RoleId = {_Rid, _SrvId}]} ->
                    {_, CardId} = list_util:keyfind(<<"card_id">>, 1, Args, {<<"card_id">>, 0}),
                    case var:get_role_var(RoleId, other, {card, CardId}, 0) of
                        0 ->
                            {_, CardNo} = list_util:keyfind(<<"card_no">>, 1, Args, {<<"card_no">>, <<"">>}),
                            {_, Title} = list_util:keyfind(<<"title">>, 1, Args, {<<"title">>, <<"">>}),
                            {_, Content} = list_util:keyfind(<<"content">>, 1, Args, {<<"content">>, <<"">>}),
                            {_, Items} = list_util:keyfind(<<"items">>, 1, Args, {<<"items">>, []}),
                            NewItems = items(Items),
                            var:set_role_var(RoleId, other, {card, CardId}, CardNo),
                            mail:local_send(RoleId, #{title => Title, content => Content, items => NewItems, source => ?mail_remark_php}),
                            ?INFO("[~w]领取礼包[~ts][~ts],道具[~w]", [RoleId, Title, Content, NewItems]),
                            {true, ?LS("发货成功")};
                        _ ->
                            {false, ?T("不能重复领取奖励")}
                    end
            end;
        _Other ->
            ?ERR("JSON 数据解释失败!_Other ~w, Data ~w", [_Other, Data]),
            {false, ?T("数据有误!")}
    end 
    ?try_do_end({false, ?LS("解析JSON出错")}).



%%% 获得角色详细信息

get_role_data({Rid, SrvId}) ->
    GetData = fun(#role{assets = Assets, partner_bag = _PartnerBag = #partner_bag{partner_list = PartnerList},
        guild_bag = GuildBag, p_bag = Bag}) ->
        {ok, {Assets, PartnerList, GuildBag, Bag}}
    end,
    case role_lib:local_call(by_id, {Rid, SrvId}, {GetData}) of
        {ok, Data} -> Data;
        _ ->
            case role_data:local_fetch(by_id, {Rid, SrvId}) of
                {error, _} -> {false, ?LS("角色信息不符合规则")};
                {_, _, #role{assets = Assets, partner_bag = #partner_bag{partner_list = PartnerList}, guild_bag = GuildBag, p_bag = Bag}} ->
                    {Assets, PartnerList, GuildBag, Bag}
            end
    end.

%% [?LS("金币"), ?LS("钻石"), ?LS("VIP_EXP"), ?LS("帮贡"), ?LS("竞技场积分"), ?LS("神格"), ?LS("友情点"), ?LS("竞猜积分"), ?LS("天梯积分")
%%  ,?LS("英雄经验"),?LS("召唤积分"),?LS("先知结晶"),?LS("远征勋章"),?LS("精英之徽")]
gen_assets_info(#assets{coin = Coin, gold = Gold, vip_exp = VipExp, guild = Guild, arena_cent = ArenaCent, hero_soul = HeroSoul, friend_point = FPoint, arena_guesscent = Guess,
    sky_coin = SkyCoin, hero_exp = HeroExp, recruit_hero = RHero, recruithigh_hero = RHHero, expedition_medal = EMedal, elite_coin = EliteCoin}) ->
    [[Coin, Gold, VipExp, Guild, ArenaCent, HeroSoul, FPoint, Guess, SkyCoin, HeroExp, RHero, RHHero, EMedal, EliteCoin]].

gen_partner_info(PartnerList) ->
    [gen_partner_info_(P) || P <- PartnerList].

gen_partner_info_(#partner{name = Name, quality = Quality, star = Star, lev = Lev, power = Power}) ->
    [Name, Quality, Star, Lev, Power].

gen_guild_info(#guild_bag{name = GuildName, lev = Lev, join_time = JoinTime}) ->
    [[GuildName, Lev, JoinTime]].

gen_bag_info(#package{items = Items}) ->
    [[item:attr(name, Bid), Num, 1]|| #item{base_id = Bid, quantity = Num} <- Items].

%% 推送代金劵
-spec notice_bond(bitstring()) -> {true, bitstring()} | {false, bitstring()}.
notice_bond(JsonStr) ->
    try
        ?INFO("notice_bond==~w", [JsonStr]),
        {L} =  ejson:decode(JsonStr),
        {_, RoleInfo} = list_util:keyfind(<<"roles">>, 1, L, {<<"roles">>, []}),
        {_, Type} = list_util:keyfind(<<"type">>, 1, L, {<<"type">>, 0}),
        if
            Type == 2 andalso RoleInfo == [] -> %% 对全服玩家执行
                role_group:pack_send(world, 21020, {?true}),
                {true, ?LS("推送成功")};
            Type == 1 andalso RoleInfo =/= [] -> %% 对个别玩家执行
                case check_role_info(RoleInfo, false, []) of
                    {false, Msg} ->
                        {false, Msg};
                    {ok, RL} ->
                        lists:foreach(fun(RoleId) -> role:pack_send(RoleId, 21020, {?true})  end, RL),
                        {true, ?LS("推送成功")}
                end;
            true ->
                {false, ?LS("不满足条件不推送")}
        end
    catch
        T:X ->
            ?ERR("解析json出错:~w  ~w:~w:~w", [JsonStr, T, X, erlang:get_stacktrace()]),
            {false, ?LS("解析JSON出错")}
    end.

%% @doc 头像审核 :[{135123,2,<<114,101,108,101,97,115,101,50>>,1,1497,1}] 
adm_verify_face_icon(Data) ->
    ?INFO("adm_verify_face_icon===~w", [Data]),
    do_adm_verify_face_icon(Data).
do_adm_verify_face_icon([]) ->
    {true, ?LS("审核成功")};
do_adm_verify_face_icon([{_Id, Status, Platform, ZoneId, Rid, _Num} | T]) when Status >= 2 ->
    case check_role_info([{Rid, Platform, ZoneId}], false, []) of
        {false, Reason} ->
            {false, Reason};
        {ok, [RoleId = {_Rid, _SrvId}]} ->
            d_ets_lib:save_d_ets(role_face_verify, {RoleId, Status}),
            role_lib:cast(by_id, RoleId, {role_face, upload_clear, []}),
            do_adm_verify_face_icon(T) 
    end;
do_adm_verify_face_icon([_ | T]) ->
    do_adm_verify_face_icon(T).
