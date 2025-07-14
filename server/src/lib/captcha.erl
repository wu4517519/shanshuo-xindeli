%%----------------------------------------------------
%% 验证码生成
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(captcha).
-export([
        get/0
        ,check/3
        ,auth/2
    ]
).

-include("common.hrl").
-define(captcha_key, {captcha_key, Cmd}).

%%----------------------------------------------------
%% 对外接口
%%----------------------------------------------------

%% @doc 判断验证码是否正确
%% Cmd = integer() 协议号
%% Data = tuple() 客户端请求数据
%% 返回false需等待客户端进行验证码验证 ok已通过客户端验证
%% 使用举例 一、rpc回调
%% handle(Cmd = xxxx, Data, Role) ->
%%     case captcha:check(rpc, Cmd, Data) of
%%          false -> ok;
%%          ok -> todo
%%     end;
%% 二、方法回调
%% captcha:check(cb_fun, 1, {fun(Role) -> todo end, []})
-spec check(monitor | rpc | cb_fun, Cmd::pos_integer(), Data::tuple()) -> ok | false.
check(monitor, Cmd, Data) ->
    {Type, {Code, ImgBin}} = captcha:get(),
    put(?captcha_key, {monitor, Code, Data, 0, 0, date:unixtime()}),
    sys_conn:pack_send(10990, {Type, Cmd, ImgBin}), %% 通知客户端打开验证码窗口进行验证
    false;
check(rpc, Cmd, Data) ->
    case erase({captcha_auth, Cmd, Data}) of
        true ->
            ok;
        _ ->
            {Type, {Code, ImgBin}} = captcha:get(),
            put(?captcha_key, {rpc, Code, Data, 0, 0, date:unixtime()}),
            sys_conn:pack_send(10990, {Type, Cmd, ImgBin}), %% 通知客户端打开验证码窗口进行验证
            false
    end;
check(cb_fun, Cmd, {Fun, Args}) ->
    check(cb_fun, Cmd, {undefined, Fun, Args});
check(cb_fun, Cmd, {Mod, Fun, Args}) ->
    {Type, {Code, ImgBin}} = captcha:get(),
    put(?captcha_key, {cb_fun, Code, {Mod, Fun, Args}, 0, 0, date:unixtime()}),
    sys_conn:pack_send(10990, {Type, Cmd, ImgBin}), %% 通知客户端打开验证码窗口进行验证
    false.

%% @doc 验证码验证请求
-spec auth(Cmd::pos_integer(), Code::non_neg_integer()) -> ok | false | {false, 0..10, ImgBin::binary()} | {refresh, 0..10, ImgBin::binary()} | {ok, Data::tuple()}.
auth(Cmd, Code) -> %% 刷新验证码
    Now = date:unixtime(),
    ?DEBUG("=====cmd=~w  code=~w ~w", [Cmd, Code, erlang:get(?captcha_key)]),
    case erlang:get(?captcha_key) of
        {Type, Code, Data, _N, _M, Time} when Time + 60 >= Now -> %% 在指定时间内验证通过
            {ok, {Type, Data}};
        {_Type, _Code, _Data, _N, _M, Now} when Code =:= 0 -> %% 请求刷新验证码 过频繁
            ok;
        {Type, _Code, Data, N, M, Time} when Code =:= 0 andalso Now =/= Time -> %% 请求刷新验证码
            {ImgType, {NewCode, ImgBin}} = captcha:get(),
            put(?captcha_key, {Type, NewCode, Data, N, M + 1, Now}),
            {refresh, ImgType, ImgBin};
        {_Type, _Code, _Data, N, _M, _Time} when N > 2 -> %% 验证失败 验证次数在合法内
            false;
        {Type, _Code, Data, N, _M, _Time} -> %% 验证失败 验证次数在合法内
            {ImgType, {NewCode, ImgBin}} = captcha:get(),
            put(?captcha_key, {Type, NewCode, Data, N + 1, 0, Now}),
            {false, ImgType, ImgBin};
        _ ->
            ok
    end.    

%% @doc 获取一张图片验证码
%% <ul>
%% <li>Code: 验证码答案</li>
%% <li>ImgBin: 二进制图片信息</li>
%% </ul>
-spec get() -> {Code, ImgBin} when
    Code :: pos_integer(),
    ImgBin :: binary().
get() ->
    Type = util:rand_list([0,2,3]),
    {Type, do(Type)}.

%%----------------------------------------------------
%% 私有函数
%%----------------------------------------------------

do(2) -> %% 加法
    A = util:rand(1, 100),
    B = util:rand(1, 100),
    Code = A + B,
    %% Str = io_lib:format("123~w+~p=?", [A, B]),
    Str = lists:concat([A, "+", B, "=?"]),
    ImgBin = img(Str, {18,20}),
    {Code, ImgBin};
do(3) -> %% 减法
    B = util:rand(1, 98),
    A = util:rand(B+1, 99),
    Code = A - B,
    %% Str = io_lib:format("2342~w-~p=?", [A, B]),
    Str = lists:concat([A, "-", B, "=?"]),
    ImgBin = img(Str, {18,20}),
    {Code, ImgBin};
do(0) -> %% 固定值
    Code = util:rand(1000, 9999),
    Str = integer_to_list(Code),
    {Code, img(Str, {28,42})}.

%% 生成验证码图片
img(String, XSpace) ->
    With = 160, 
    Height = 50,
    Img = egd:create(With, Height),
    noise(point, 80, {With, Height}, Img),
    noise(line, 10, {With, Height}, Img),
    noise(rectangle, 5, {With, Height}, Img),
    P = {util:rand(5, 15), util:rand(10, 30)},
    lineup(String, Img, XSpace, P),
    Bin = egd:render(Img, png),
    %% egd:save(Bin, "./captcha.png"),
    ?DEBUG("====~w", [Img]),
    erlang:unlink(Img),
    egd:destroy(Img),
    Bin.

%% 问题显示处理
lineup([], _Img, _XSpace, _P) -> ok;
lineup([H | T], Img, {X1,X2}, {X, Y} = P0) ->
    %% P = {X + 16, Y},
    Color = egd:color({util:rand(0, 255), util:rand(0, 255), util:rand(0, 255)}),
    Font = {util:rand(12, 14), util:rand(14, 16), util:rand(1, 3)},
    draw([H], Img, P0, Font, Color),
    P = {X + util:rand(X1, X2), Y + util:rand(-5, 5)},
    lineup(T, Img, {X1, X2}, P).

%% 加噪点
noise(_Mod, 0, _, _Img) -> ok;
noise(Mod = point, N, {With, Height}, Img) -> %% 点形噪点
    Color = egd:color({util:rand(0, 255), util:rand(0, 255), util:rand(0, 255)}),
    X = util:rand(1, With),
    Y = util:rand(1, Height),
    egd:rectangle(Img, {X, Y}, {X + 1, Y + 1} , Color),
    noise(Mod, N - 1, {With, Height}, Img);
noise(Mod = line, N, {With, Height}, Img) -> %% 线形噪点
    Color = egd:color({util:rand(0, 255), util:rand(0, 255), util:rand(0, 255)}),
    X0 = util:rand(0, With),
    Y0 = util:rand(0, Height),
    X1 = util:rand(X0, X0 + 15),
    Y1 = util:rand(Y0 - 5, Y0 + 5),
    egd:line(Img, {X0, Y0}, {X1, Y1} , Color),
    noise(Mod, N - 1, {With, Height}, Img);
noise(Mod = rectangle, N, {With, Height}, Img) -> %% 矩形噪点
    Color = egd:color({util:rand(0, 255), util:rand(0, 255), util:rand(0, 255)}),
    X0 = util:rand(0, With),
    Y0 = util:rand(0, Height),
    R = util:rand(5, 12),
    egd:rectangle(Img, {X0, Y0}, {X0 + R, Y0 + R} , Color),
    noise(Mod, N - 1, {With, Height}, Img).

%% 画数字
draw("0", Img, {X, Y}, {W, H, Wei}, Color) ->
    egd:filledRectangle(Img, {X, Y}, {X + Wei, Y + H} , Color),
    egd:filledRectangle(Img, {X, Y}, {X + W, Y + Wei} , Color),
    egd:filledRectangle(Img, {X + W - Wei, Y}, {X + W, Y + H} , Color),
    egd:filledRectangle(Img, {X, Y + H}, {X + W, Y + H + Wei} , Color),
    ok;

draw("1", Img, {X, Y}, {_W, H, Wei}, Color) ->
    egd:filledRectangle(Img, {X, Y}, {X + Wei, Y + H + Wei} , Color),
    ok;

draw("2", Img, {X, Y}, {W, H, Wei}, Color) ->
    egd:filledRectangle(Img, {X, Y}, {X + W, Y + Wei} , Color),
    egd:filledRectangle(Img, {X + W - Wei, Y}, {X + W, Y + H / 2} , Color),
    egd:filledRectangle(Img, {X, Y + H / 2}, {X + W, Y + H / 2 + Wei} , Color),
    egd:filledRectangle(Img, {X, Y + H / 2}, {X + Wei, Y + H} , Color),
    egd:filledRectangle(Img, {X, Y + H}, {X + W, Y + H + Wei} , Color),
    ok;

draw("3", Img, {X, Y}, {W, H, Wei}, Color) ->
    egd:filledRectangle(Img, {X, Y}, {X + W, Y + Wei} , Color),
    egd:filledRectangle(Img, {X + W - Wei, Y + Wei}, {X + W, Y + H} , Color),
    egd:filledRectangle(Img, {X, Y + H / 2}, {X + W, Y + H / 2 + Wei} , Color),
    egd:filledRectangle(Img, {X, Y + H}, {X + W, Y + H + Wei} , Color),
    ok;

draw("4", Img, {X, Y}, {W, H, Wei}, Color) ->
    egd:filledRectangle(Img, {X, Y}, {X + Wei, Y + H /2} , Color),
    egd:filledRectangle(Img, {X, Y + H / 2}, {X + W, Y + H / 2 + Wei} , Color),
    egd:filledRectangle(Img, {X + W - Wei, Y}, {X + W, Y + H + Wei} , Color),
    ok;

draw("5", Img, {X, Y}, {W, H, Wei}, Color) ->
    egd:filledRectangle(Img, {X, Y}, {X + Wei, Y + H / 2} , Color),
    egd:filledRectangle(Img, {X, Y}, {X + W, Y + Wei} , Color),
    egd:filledRectangle(Img, {X + W - Wei, Y + H / 2}, {X + W, Y + H} , Color),
    egd:filledRectangle(Img, {X, Y + H / 2}, {X + W, Y + H / 2 + Wei} , Color),
    egd:filledRectangle(Img, {X, Y + H}, {X + W, Y + H + Wei} , Color),
    ok;

draw("6", Img, {X, Y}, {W, H, Wei}, Color) ->
    egd:filledRectangle(Img, {X, Y}, {X + Wei, Y + H} , Color),
    egd:filledRectangle(Img, {X, Y}, {X + W, Y + Wei} , Color),
    egd:filledRectangle(Img, {X + W - Wei, Y + H / 2}, {X + W, Y + H} , Color),
    egd:filledRectangle(Img, {X, Y + H / 2}, {X + W, Y + H / 2 + Wei} , Color),
    egd:filledRectangle(Img, {X, Y + H}, {X + W, Y + H + Wei} , Color),
    ok;

draw("7", Img, {X, Y}, {W, H, Wei}, Color) ->
    egd:filledRectangle(Img, {X, Y}, {X + W, Y + Wei} , Color),
    egd:filledRectangle(Img, {X + W - Wei, Y + Wei}, {X + W, Y + H + Wei} , Color),
    ok;

draw("8", Img, {X, Y}, {W, H, Wei}, Color) ->
    egd:filledRectangle(Img, {X, Y}, {X + Wei, Y + H} , Color),
    egd:filledRectangle(Img, {X, Y}, {X + W, Y + Wei} , Color),
    egd:filledRectangle(Img, {X + W - Wei, Y}, {X + W, Y + H} , Color),
    egd:filledRectangle(Img, {X, Y + H / 2}, {X + W, Y + H / 2 + Wei} , Color),
    egd:filledRectangle(Img, {X, Y + H}, {X + W, Y + H + Wei} , Color),
    ok;

draw("9", Img, {X, Y}, {W, H, Wei}, Color) ->
    egd:filledRectangle(Img, {X, Y}, {X + Wei, Y + H / 2} , Color),
    egd:filledRectangle(Img, {X, Y}, {X + W, Y + Wei} , Color),
    egd:filledRectangle(Img, {X + W - Wei, Y}, {X + W, Y + H} , Color),
    egd:filledRectangle(Img, {X, Y + H / 2}, {X + W, Y + H / 2 + Wei} , Color),
    egd:filledRectangle(Img, {X, Y + H}, {X + W, Y + H + Wei} , Color),
    ok;

draw("+", Img, {X, Y}, {W, H, Wei}, Color) ->
    egd:filledRectangle(Img, {X, Y + H / 2}, {X + W, Y + H / 2 + Wei} , Color),
    egd:filledRectangle(Img, {X + trunc(W / 2 - Wei / 2), Y + Wei}, {X + trunc(W / 2 - Wei / 2) + Wei, Y + H} , Color),
    ok;

draw("-", Img, {X, Y}, {W, H, Wei}, Color) ->
    egd:filledRectangle(Img, {X, Y + H / 2}, {X + W, Y + H / 2 + Wei} , Color),
    ok;

draw("=", Img, {X, Y}, {W, H, Wei}, Color) ->
    egd:filledRectangle(Img, {X, Y + H / 2 - Wei - 2}, {X + W, Y + H / 2 - 2} , Color),
    egd:filledRectangle(Img, {X, Y + H / 2 + Wei}, {X + W, Y + H / 2 + Wei * 2} , Color),
    ok;

draw("?", Img, {X, Y}, {W, H, Wei}, Color) ->
    egd:filledRectangle(Img, {X, Y + H / 2}, {X + Wei, Y + H - Wei * 1.5} , Color),
    egd:filledRectangle(Img, {X, Y}, {X + W, Y + Wei} , Color),
    egd:filledRectangle(Img, {X + W - Wei, Y}, {X + W, Y + H / 2} , Color),
    egd:filledRectangle(Img, {X, Y + H / 2}, {X + W, Y + H / 2 + Wei} , Color),
    egd:filledRectangle(Img, {X, Y + H}, {X + Wei, Y + H + Wei} , Color),
    ok;

draw(_, _Img, _P, _F, _Color) -> 
    ignore.
