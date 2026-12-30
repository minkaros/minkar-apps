/*
 * SPDX-License-Identifier: BSD-2-Clause
 * Copyright (c) 2026 The Minkar contributors
 * Part of Minkar.
 *
 * Calculator's engine without its window: keys given as a string, the
 * display read back. Prints "ok NAME" or "FAIL NAME: got X, expected Y".
 *
 * Keys: digits and A-F, '.', + - * / ^ (x^y), '=', 'c' (C), 'a' (AC),
 * '(' ')', '%', 'n' (negate), 'E' (EE) in decimal; "{fn}" a function by
 * name; "[m+]" memory.
 */

#import <Foundation/Foundation.h>
#import "CLEngine.h"

@interface Tape : NSObject <CLEngineDelegate>
@property (nonatomic, strong) NSMutableArray *lines;
@end

@implementation Tape
- (void)engine:(CLEngine *)engine finishedExpression:(NSString *)expression result:(NSString *)result
{
    [_lines addObject:[NSString stringWithFormat:@"%@ = %@", expression, result]];
}
@end

static int failures;

static void press(CLEngine *e, NSString *keys)
{
    NSDictionary *functions = @{ @"sin": @(CLFnSin), @"cos": @(CLFnCos), @"tan": @(CLFnTan),
        @"asin": @(CLFnAsin), @"sqrt": @(CLFnSqrt), @"cbrt": @(CLFnCbrt), @"sq": @(CLFnSquare),
        @"fact": @(CLFnFactorial), @"ln": @(CLFnLn), @"log": @(CLFnLog10), @"inv": @(CLFnReciprocal),
        @"not": @(CLFnOnesComplement), @"neg2": @(CLFnTwosComplement), @"rol": @(CLFnRotateLeft),
        @"ror": @(CLFnRotateRight), @"shl": @(CLFnShiftLeft), @"shr": @(CLFnShiftRight),
        @"byteflip": @(CLFnByteFlip), @"wordflip": @(CLFnWordFlip), @"exp": @(CLFnExp) };
    NSDictionary *operators = @{ @"and": @(CLOpAnd), @"or": @(CLOpOr), @"xor": @(CLOpXor), @"nor": @(CLOpNor),
        @"shlby": @(CLOpShiftLeftBy), @"shrby": @(CLOpShiftRightBy), @"root": @(CLOpRoot),
        @"logy": @(CLOpLogBase) };
    NSUInteger i = 0, n = [keys length];

    while (i < n) {
        unichar c = [keys characterAtIndex:i];
        if (c == '{' || c == '[' || c == '<') {
            unichar close = c == '{' ? '}' : c == '[' ? ']' : '>';
            NSRange end = [keys rangeOfString:[NSString stringWithFormat:@"%C", close] options:0
                range:NSMakeRange(i, n - i)];
            NSString *word = [keys substringWithRange:NSMakeRange(i + 1, end.location - i - 1)];
            if (c == '{')
                [e inputFunction:(CLFunction)[functions[word] integerValue]];
            else if (c == '<')
                [e inputOperator:(CLOperator)[operators[word] integerValue]];
            else
                [e inputMemory:[word isEqual:@"mc"] ? CLMemoryClear : [word isEqual:@"m+"] ? CLMemoryAdd
                    : [word isEqual:@"m-"] ? CLMemorySubtract : CLMemoryRecall];
            i = end.location + 1;
            continue;
        }
        if (c >= '0' && c <= '9')
            [e inputDigit:c - '0'];
        else if (c >= 'A' && c <= 'F' && [e mode] == CLModeProgrammer)
            [e inputDigit:c - 'A' + 10];
        else switch (c) {
        case '.': [e inputPoint]; break;
        case '+': [e inputOperator:CLOpAdd]; break;
        case '-': [e inputOperator:CLOpSubtract]; break;
        case '*': [e inputOperator:CLOpMultiply]; break;
        case '/': [e inputOperator:CLOpDivide]; break;
        case '^': [e inputOperator:CLOpPower]; break;
        case '=': [e equals]; break;
        case 'c': [e clear]; break;
        case 'a': [e clearAll]; break;
        case '(': [e openParenthesis]; break;
        case ')': [e closeParenthesis]; break;
        case '%': [e inputFunction:CLFnPercent]; break;
        case 'n': [e inputFunction:CLFnNegate]; break;
        case 'E': [e inputExponent]; break;
        case 'p': [e inputConstant:CLConstPi]; break;
        case '<': break;
        case ' ': break;
        }
        i++;
    }
}

static void check(CLEngine *e, NSString *name, NSString *keys, NSString *expected)
{
    [e clearAll];
    press(e, keys);
    NSString *got = [e displayString];
    if ([got isEqualToString:expected])
        printf("ok %s\n", [name UTF8String]);
    else {
        printf("FAIL %s: got %s, expected %s\n", [name UTF8String], [got UTF8String], [expected UTF8String]);
        failures++;
    }
}

int main(void)
{
    @autoreleasepool {
        CLEngine *e = [CLEngine new];
        Tape *tape = [Tape new];
        tape.lines = [NSMutableArray new];
        [e setDelegate:tape];

        /* Basic */
        check(e, @"addition", @"12+7=", @"19");
        check(e, @"multiplication before addition", @"2+3*4=", @"14");
        check(e, @"left to right at one level", @"10-4-3=", @"3");
        check(e, @"division", @"10/4=", @"2.5");
        check(e, @"a repeated = repeats the last operation", @"2+3==", @"8");
        check(e, @"and on a new number", @"10*2=5=", @"10");
        check(e, @"an operator replaces the one before", @"5+*3=", @"15");
        check(e, @"the result so far after an operator", @"2*3+", @"6");
        check(e, @"= after an operator uses the value shown", @"3+=", @"6");
        check(e, @"percent of the operand before + or -", @"50+10%=", @"55");
        check(e, @"percent alone", @"5%", @"0.05");
        check(e, @"percent after *", @"200*5%=", @"10");
        check(e, @"0.1 + 0.2 shows 0.3", @"0.1+0.2=", @"0.3");
        check(e, @"1/3 to fifteen digits", @"1/3=", @"0.333333333333333");
        check(e, @"division by zero is an error", @"5/0=", @"Error");
        check(e, @"a digit after an error starts again", @"5/0=7", @"7");
        check(e, @"negate while typing", @"12n", @"-12");
        check(e, @"negate the result", @"2+3=n", @"-5");
        check(e, @"one point only", @"1.2.3", @"1.23");
        check(e, @"a leading point", @".5+1=", @"1.5");
        check(e, @"C clears the number, the operator stays", @"5+3c4=", @"9");
        check(e, @"C then C clears everything", @"5+3cc4=", @"4");
        check(e, @"large numbers in scientific notation", @"99999999*99999999*99999999=", @"9.9999997e23");
        check(e, @"sixteen digits at most", @"12345678901234567890", @"1234567890123456");

        [e setMode:CLModeScientific];
        [e setRadians:NO];
        check(e, @"parentheses", @"(2+3)*4=", @"20");
        check(e, @"nested parentheses", @"2*(3+(4-1))=", @"12");
        check(e, @"x^y before *", @"2*3^2=", @"18");
        check(e, @"x^y is right-associative", @"2^3^2=", @"512");
        check(e, @"sin 30° is 0.5", @"30{sin}", @"0.5");
        check(e, @"sin 180° is 0", @"180{sin}", @"0");
        check(e, @"tan 90° has no value", @"90{tan}", @"Error");
        check(e, @"asin 1 is 90°", @"1{asin}", @"90");
        check(e, @"square root", @"144{sqrt}", @"12");
        check(e, @"cube root of a negative number", @"27n{cbrt}", @"-3");
        check(e, @"the cube root of -8 with y-root", @"8n<root>3=", @"-2");
        check(e, @"10 factorial", @"10{fact}", @"3628800");
        check(e, @"log10 1000", @"1000{log}", @"3");
        check(e, @"log of 8 in base 2", @"8<logy>2=", @"3");
        check(e, @"ln e", @"1{exp}{ln}", @"1");
        check(e, @"reciprocal", @"4{inv}", @"0.25");
        check(e, @"EE", @"2E3+1=", @"2001");
        check(e, @"EE with a negative exponent", @"5E2n=", @"0.05");
        check(e, @"memory", @"[mc]7[m+]3[m+][mr]", @"10");
        check(e, @"memory subtracted and cleared", @"[mc]7[m+]2[m-][mr]*2=", @"10");
        [e setRadians:YES];
        check(e, @"sin π/2 in radians", @"p/2={sin}", @"1");
        [e setRadians:NO];

        [e setMode:CLModeProgrammer];
        [e setBase:16];
        check(e, @"hex digits", @"FF", @"0xFF");
        check(e, @"hex addition", @"FF+1=", @"0x100");
        check(e, @"AND", @"F0<and>3C=", @"0x30");
        check(e, @"OR", @"F0<or>F=", @"0xFF");
        check(e, @"XOR", @"FF<xor>F=", @"0xF0");
        check(e, @"shift left by", @"1<shlby>8=", @"0x100");
        check(e, @"rotate right takes bit 0 to bit 63", @"1{ror}", @"0x8000000000000000");
        check(e, @"one's complement", @"0{not}", @"0xFFFFFFFFFFFFFFFF");
        check(e, @"byte flip", @"1234{byteflip}", @"0x3412");
        check(e, @"word flip", @"12345678{wordflip}", @"0x56781234");
        check(e, @"64 bits, no more", @"FFFFFFFFFFFFFFFF1", @"0xFFFFFFFFFFFFFFFF");
        [e setBase:10];
        check(e, @"decimal shows signed", @"5{neg2}", @"-5");
        check(e, @"integer division", @"7/2=", @"3");
        check(e, @"division by zero", @"7/0=", @"Error");
        check(e, @"no decimal point", @"1.5", @"15");
        [e setBase:8];
        check(e, @"octal ignores 8 and 9", @"1789", @"17");
        [e setBase:16];
        [e clearAll];
        press(e, @"A");
        [e setMode:CLModeBasic];
        if ([[e displayString] isEqualToString:@"10"])
            printf("ok the programmer's value goes to Basic\n");
        else {
            printf("FAIL the programmer's value goes to Basic: got %s\n", [[e displayString] UTF8String]);
            failures++;
        }

        /* The paper tape: the expression, then = result. */
        [e clearAll];
        [tape.lines removeAllObjects];
        press(e, @"3+4*2=");
        press(e, @"5%=");
        NSString *t = [tape.lines componentsJoinedByString:@"|"];
        if ([t isEqualToString:@"3 + 4 * 2 = 11|5% * 2 = 0.1"])
            printf("ok the paper tape\n");
        else {
            printf("FAIL the paper tape: got %s\n", [t UTF8String]);
            failures++;
        }
        [e clearAll];
        [tape.lines removeAllObjects];
        [e setMode:CLModeScientific];
        press(e, @"(2+3)*4=");
        t = [tape.lines componentsJoinedByString:@"|"];
        if ([t isEqualToString:@"(2 + 3) * 4 = 20"])
            printf("ok the paper tape with parentheses\n");
        else {
            printf("FAIL the paper tape with parentheses: got %s\n", [t UTF8String]);
            failures++;
        }
    }
    return failures ? 1 : 0;
}
