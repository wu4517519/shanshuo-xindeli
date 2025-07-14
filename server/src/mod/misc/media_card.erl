%%----------------------------------------------------
% 媒体卡相关
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(media_card).
-export([
    exchange/2
    ,is_finish/1
]).
-include("common.hrl").
-include("role.hrl").
-include("gain.hrl").
-include("var.hrl").
-include("log.hrl").

%% @doc 兑换媒体卡
-spec exchange(#role{}, CardId::bitstring()) -> {ok, #role{}} | {false, bitstring()}.
exchange(Role, CardId) when byte_size(CardId) >= 1 andalso byte_size(CardId) < 33 ->
    exchange_global(Role, CardId);
exchange(_Role, _CardId) ->
    {false, ?T("卡号不存在")}.

%% 领取公共媒体卡
exchange_global(Role = #role{m_media_card_type = AllCardType, account = Account, id = {Rid, _SrvId}, platform = Platform, zone_id = ZoneId, channel = ChannelName, name = Name, lev = Lev}, CardId0) ->
    CardId = ?l2b([string_util:trim(?b2l(CardId0))]),
    Url = lists:concat(["http://", game_lib:oss_url(),"/index.php/card/send"]),
    Time = date:unixtime(),
    Sign = string_util:md5(lists:concat([?b2l(?GAME_NAME), Time, ?OSS_KEY])),
    List = [{product_name, ?GAME_NAME}, {date_time, Time}, {sign, Sign}, {platform_name, Platform}, {channel_name, ChannelName}, {gameserver_no, ZoneId}, {no, CardId}, {role_id, Rid}, {role_name, Name}, {account, Account}, {lv, Lev}],
    Body = game_lib:to_url_body_str(List),
    ?DEBUG("~ts==>~ts", [Url, Body]),
    case catch httpc:request(post, {Url, [], "application/x-www-form-urlencoded", Body}, [{timeout, 5000}], []) of
        {ok, {_StatusLine, _Headers, RtnBody}} ->
            case catch ejson:decode(RtnBody) of
                {[{<<"success">>, true}, {<<"message">>, {L}}]} ->
                    {_, Type} = lists:keyfind(<<"card_id">>, 1, L),
                    {_, TName} = lists:keyfind(<<"card_name">>, 1, L),
                    {_, GroupId} = lists:keyfind(<<"group_id">>, 1, L),
                    {_, Title} = lists:keyfind(<<"title">>, 1, L),
                    {_, Content} = lists:keyfind(<<"content">>, 1, L),
                    {_, Items0} = lists:keyfind(<<"item">>, 1, L),
                    Items = adm:items(Items0),
                    GL = format:val_to_gain(Items, media_card_make),
                    {ok, NRole, #gain_loss_opts{return_gl = RetGL}} = role_gain:do_mail(Role, GL, Title, Content, ?mail_remark_card),
                    notice:assets(RetGL),
                    log:log_gain(GL, Role, NRole, ?log_media_card, util:fbin("领取媒体卡card_id=~s,type=~w[~ts]group_id=~w", [CardId,Type,TName, GroupId])),
                    NRole2 = NRole#role{m_media_card_type = [Type | AllCardType]},
                    is_finish(NRole2),
                    var:set_role_var(Role#role.id, other, {card, Type}, CardId),
                    {ok, NRole2};
                {[{<<"success">>, false},{<<"message">>, Msg}]} when is_binary(Msg) ->
                    {false, Msg};
                _ ->
                    ?ERR("ret==>~ts", [RtnBody]),
                    {false, ?T("领取失败")}
            end;
        {error, _Reason} ->
            ?ERR("领取媒体卡接口提交异常~w", [_Reason]),
            {false, ?T("领取失败")};
        Any ->
            ?ERR("领取媒体卡接口提交异常~w", [Any]),
            {false, ?T("领取失败")}
    end.

%% @doc 判断微信活动是否已领取
-spec is_finish(#role{}) -> ok.
is_finish(Role = #role{m_media_card_type = List}) ->
    sys_conn:pack_send(10946, {?true}).
