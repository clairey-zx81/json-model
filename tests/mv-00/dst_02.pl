#! /usr/bin/perl -CDSA
use utf8;
use strict;
use warnings;
no warnings "uninitialized";
use JSON::JsonModel;
use constant JMC_VERSION => "2";


sub json_model_1($$$);
my %check_model_map;

sub json_model_1($$$)
{
    my ($val, $path, $rep) = @_;
    my $res;
    if (jm_is_object($val))
    {
        $res = 1;
        my $compats_0 = 0x3f;
        my $shared_must_0 = 0;
        my $must_0_0 = 0;
        my $must_1_0 = 0;
        my $must_2_0 = 0;
        my $must_3_0 = 0;
        my $must_4_0 = 0;
        my $must_5_0 = 0;
        scalar keys %$val;
        for my $prop_0 (sort keys %$val)
        {
            my $pval_0 = $$val{$prop_0};
            if ($prop_0 eq "a")
            {
                $res = jm_is_integer($pval_0) && $pval_0 >= 1;
                $shared_must_0++;
            }
            elsif ($prop_0 eq "b")
            {
                $res = jm_is_integer($pval_0) && $pval_0 >= 0;
                $compats_0 &= 0x7;
                $must_0_0++;
                $must_1_0++;
                $must_2_0++;
            }
            elsif ($prop_0 eq "c")
            {
                $res = jm_is_integer($pval_0) && $pval_0 >= 0;
                $compats_0 &= 0x38;
                $must_3_0++;
                $must_4_0++;
                $must_5_0++;
            }
            elsif ($prop_0 eq "d")
            {
                $res = jm_is_boolean($pval_0);
                $compats_0 &= 0x9;
                $must_0_0++;
                $must_3_0++;
            }
            elsif ($prop_0 eq "e")
            {
                $res = jm_is_boolean($pval_0);
                $compats_0 &= 0x12;
                $must_1_0++;
                $must_4_0++;
            }
            elsif ($prop_0 eq "f")
            {
                $res = jm_is_boolean($pval_0);
                $compats_0 &= 0x24;
                $must_2_0++;
                $must_5_0++;
            }
            else
            {
                $res = 0;
            }
            $res = 0 if $compats_0 == 0x0;
            last unless $res;
        }
        $res = $shared_must_0 == 1 && (($compats_0 & 0x1) && $must_0_0 == 2 || ($compats_0 & 0x2) && $must_1_0 == 2 || ($compats_0 & 0x4) && $must_2_0 == 2 || ($compats_0 & 0x8) && $must_3_0 == 2 || ($compats_0 & 0x10) && $must_4_0 == 2 || ($compats_0 & 0x20) && $must_5_0 == 2) if $res;
    }
    else
    {
        $res = 0;
    }
    return $res;
}


# initialization of global variables

our $initialized = 0;

sub check_model_init()
{
    if (!$initialized)
    {
        $initialized = 1;
        %check_model_map = (
            "" => \&json_model_1,
        );
    }
}

sub check_model_free()
{
    if ($initialized)
    {
        $initialized = 0;
        %check_model_map = ();
    }
}

sub check_model_mapper($)
{
    my ($name) = @_;
    die "unexpected model name \"$name\"" unless exists $check_model_map{$name};
    return $check_model_map{$name};
}

sub check_model($$$)
{
    my ($json, $name, $rep) = @_;
    die "unexpected model name \"$name\"" unless exists $check_model_map{$name};
    my $path = defined $rep ? [] : undef;
    return $check_model_map{$name}($json, $path, $rep);
}

#
# SCRIPT EXECUTION
#
check_model_init();
jm_main(\&check_model, \%check_model_map, JMC_VERSION);
check_model_free();
