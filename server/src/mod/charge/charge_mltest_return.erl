%%----------------------------------------------------
% 玩家回归返利处理
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(charge_mltest_return).
-export([
    ready/1
    ,level_up/2
    ,check_return/1
]).
-include("common.hrl").
-include("role.hrl").
-include("var.hrl").
-include("log.hrl").

%% @doc 玩家准备完成
-spec ready(#role{}) -> {ok, #role{}}.
ready(Role) ->
    case put(ready_charge_ready, ?true) of 
        undefined ->
            check_return(Role);
        _ ->
          {ok, Role} 
    end.

%% @doc 角色升级
-spec level_up(OldRole::#role{}, #role{}) -> {ok, #role{}}.
level_up(_OldRole, Role = #role{}) ->
    check_return(Role).

get_account(#role{account = Account, reg_channel = RegChannel}) when RegChannel =:= <<"66_1">> ->
    case charge_oppo_acc_data:get(Account) of 
        undefined -> Account;
        NewAcc -> NewAcc 
    end;
get_account(#role{account = Account}) -> Account.

%% @doc 检查玩家回归
-spec check_return(#role{}) -> {ok, #role{}}.
check_return(all) ->
    role_group:apply(world, {1, 300000, ?MODULE, check_return, []});
%% check_return(Role = #role{id = {Rid, SrvId}, account = _Account, name = Name, platform = Platform, reg_channel = RegChannel, lev = Lev}) 
%%   when Lev >= 10 andalso (Platform =:= <<"symix">> orelse Platform =:= <<"symix2">>) ->
%%     case var:get_var(Role, other, ?var_other_charge_return) of
%%         2 ->
%%             {ok, Role};
%%         _A ->
%%             case game_lib:register_host() of
%%             %% case "register.yhdl.shiyuegame.com" of
%%                 "" -> {ok, Role};
%%                 undefined -> {ok, Role};
%%                 RIP ->
%%                     Account = get_account(Role),
%%                     PostUrl = binary_to_list(util:format("http://~s/index.php/gold/retback", [RIP])),
%%                     AccGroup = login_rpc:acc_group(RegChannel),
%%                     List = [{<<"account">>, Account}, {<<"rid">>, Rid}, {<<"srv_id">>, SrvId}, {<<"reg_channel">>, RegChannel}, {<<"acc_group">>, AccGroup}],
%%                     Body = game_lib:to_url_body_str(List),
%%                     case catch httpc:request(post, {PostUrl, [], "application/x-www-form-urlencoded", Body}, [{timeout, 5000}], []) of
%%                         {ok, {_StatusLine, _Headers, _RtnBody}} ->
%%                             %% ?INFO("~s", [_RtnBody]),
%%                             case _RtnBody of
%%                                 [$o,$k,$, | Str] ->
%%                                     {ok, RetList} = util:string_to_term(Str),
%%                                     {ok, Role1} = 
%%                                     case lists:keyfind(money, 1, RetList) of
%%                                         {money, Money} when Money > 0 ->
%%                                             {_, Days} = lists:keyfind(days, 1, RetList),
%%                                             Gold = 
%%                                             if 
%%                                                 Days >= 7 -> round(Money * 20);
%%                                                 Days >= 5 -> round(Money * 18);
%%                                                 Days >= 3 -> round(Money * 17);
%%                                                 Days >= 2 -> round(Money * 16);
%%                                                 true -> round(Money * 14) 
%%                                             end,
%%                                             ?INFO("~s[~ts]=charge_return==>gold:~w money:~w days:~w", [Account, Name, Gold, Money, Days]),
%%                                             mail:add(Role, {?T("渠道删档测试充值返利"), color:msg(?T("亲爱的冒险者大人：\n    由于您在删档计费期间累计充值~w钻石，这是您的测试返利~w钻石，请注意查收。
%% 注：仅首个达到10级的角色可领取"),[round(Money*10), Gold]), [{gold, Gold}], [], ?mail_remark_return});
%%                                         _ ->
%%                                             {ok, Role}
%%                                     end,
%%                                     %% case lists:keyfind(lev, 1, RetList) of
%%                                     %%     {lev, Lev} when Lev > 0 ->
%%                                     %%         ?INFO("~s[~ts]=role_return==>lev:~w", [Account, Name, Lev]),
%%                                     %%         mail:send({Rid, SrvId}, {?T("欢迎回归"), color:msg(?T("亲爱的领主大人，欢迎回归！为了感谢您对我们游戏的支持热爱，特献上回归大礼包请查收！祝您游戏愉快！"),[]), [], [], ?mail_remark_return});
%%                                     %%     _ ->
%%                                     %%         skip 
%%                                     %% end,
%%                                     {ok, var:set_var(Role1, other, ?var_other_charge_return, 2)};
%%                                 _Other ->
%%                                     ?ERR("_RtnBody ~w", [_RtnBody]),
%%                                     {ok, Role}
%%                             end;
%%                         {error, _Reason} ->
%%                             ?ERR("钻石返还接口提交异常error ~w", [_Reason]),
%%                             {ok, Role};
%%                         Any ->
%%                             ?ERR("钻石返还接口提交异常Any ~w", [Any]),
%%                             {ok, Role}
%%                     end
%%             end
%%     end;
check_return(Role) ->
    {ok, Role}.
