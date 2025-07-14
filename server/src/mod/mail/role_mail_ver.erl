%%----------------------------------------------------
%% 角色邮件版本转换
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(role_mail_ver).
-export([
    do/1
]).
-include("common.hrl").
-include("role.hrl").
-include("mail.hrl").

do(Mails) when is_list(Mails) ->
    NList = [Mail#mail{items = [item_ver:do(I, #{}) || I <- Items]}|| Mail = #mail{items = Items} <- Mails],
    {ok, NList};
do(Mails) ->
    ?ERR("未知的旧数据:~w", [Mails]),
    {ok, Mails}.